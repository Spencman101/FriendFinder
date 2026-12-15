import assert from 'node:assert/strict';
import test from 'node:test';
import {
  AllEventsApiClient,
  AllEventsApiError,
  type CitySuggestion,
} from './allEventsApi.js';

function jsonResponse(
  body: unknown,
  status = 200,
  headers: Record<string, string> = {},
): Response {
  return new Response(JSON.stringify(body), { status, headers });
}

test('city event search sends documented params and keeps event IDs as strings', async () => {
  let requestUrl: URL | undefined;
  let requestHeaders: Headers | undefined;
  const client = new AllEventsApiClient('test-key', {
    fetchImplementation: async (input, init) => {
      requestUrl = new URL(input.toString());
      requestHeaders = new Headers(init?.headers);
      return jsonResponse({
        error: 0,
        data: [{ event_id: '8000001234509', eventname: 'Outdoor Music' }],
      });
    },
  });

  const response = await client.listEventsByCity({
    city: 'Austin',
    state: 'TX',
    country: 'United States',
    interests: ['outdoor', 'music'],
    page: 0,
  });

  assert.equal(requestUrl?.pathname, '/v1/events/list_es');
  assert.equal(requestUrl?.searchParams.get('city'), 'Austin');
  assert.equal(requestUrl?.searchParams.get('state'), 'TX');
  assert.equal(requestUrl?.searchParams.get('country'), 'United States');
  assert.equal(requestUrl?.searchParams.get('category'), 'outdoor,music');
  assert.equal(requestUrl?.searchParams.get('category_op'), 'or');
  assert.equal(requestUrl?.searchParams.get('reqRows'), '10');
  assert.equal(requestUrl?.searchParams.get('page'), '0');
  assert.equal(requestUrl?.searchParams.get('cached'), 'true');
  assert.equal(requestHeaders?.get('X-API-Key'), 'test-key');
  assert.equal(response.data[0]?.event_id, '8000001234509');
});

test('city suggestions reads the documented city fields', async () => {
  const city: CitySuggestion = {
    city: 'Austin',
    state: 'TX',
    state_name: 'Texas',
    country: 'United States',
    country_code: 'US',
    latitude: 30.2672,
    longitude: -97.7431,
    timezone: '-06:00',
    url: 'https://allevents.in/austin',
  };
  const client = new AllEventsApiClient('test-key', {
    fetchImplementation: async (input) => {
      const url = new URL(input.toString());
      assert.equal(url.pathname, '/v1/geo/city_suggestion');
      assert.equal(url.searchParams.get('city'), 'Austin');
      assert.equal(url.searchParams.get('cached'), 'true');
      return jsonResponse({ data: [city] });
    },
  });

  const response = await client.suggestCities('Austin');

  assert.equal(response.data[0]?.state, 'TX');
});

test('event details requests the documented event_id parameter', async () => {
  const client = new AllEventsApiClient('test-key', {
    fetchImplementation: async (input, init) => {
      const url = new URL(input.toString());
      assert.equal(url.pathname, '/v1/get_event');
      assert.equal(url.searchParams.get('event_id'), '8000001234509');
      assert.equal(url.searchParams.get('cached'), 'true');
      assert.equal(new Headers(init?.headers).get('X-API-Key'), 'test-key');
      return jsonResponse({
        error: 0,
        data: { event_id: '8000001234509', eventname: 'Outdoor Music' },
      });
    },
  });

  const response = await client.getEvent('8000001234509');

  assert.equal(response.data.event_id, '8000001234509');
});

test('HTTP 200 with error above zero is rejected with the API code', async () => {
  const client = new AllEventsApiClient('test-key', {
    fetchImplementation: async () =>
      jsonResponse({
        error: 1,
        code: 'not_in_coverage',
        message: 'This city is not in your coverage.',
        data: [],
      }),
  });

  await assert.rejects(
    client.listEventsByCity({
      city: 'Austin',
      country: 'United States',
      page: 0,
    }),
    (error: unknown) =>
      error instanceof AllEventsApiError &&
      error.status === 200 &&
      error.apiCode === 'not_in_coverage',
  );
});

test('429 honors Retry-After and retries the request', async () => {
  const waits: number[] = [];
  let calls = 0;
  const client = new AllEventsApiClient('test-key', {
    sleep: async (milliseconds) => {
      waits.push(milliseconds);
    },
    fetchImplementation: async () => {
      calls += 1;
      return calls === 1
        ? jsonResponse(
            { error: 1, code: 'rate_limited', message: 'Wait.' },
            429,
            { 'Retry-After': '3' },
          )
        : jsonResponse({ error: 0, data: [] });
    },
  });

  await client.suggestCities('Austin');

  assert.equal(calls, 2);
  assert.deepEqual(waits, [3000]);
});

test('5xx responses back off and other 4xx responses are not retried', async () => {
  const waits: number[] = [];
  let calls = 0;
  const client = new AllEventsApiClient('test-key', {
    sleep: async (milliseconds) => {
      waits.push(milliseconds);
    },
    fetchImplementation: async () => {
      calls += 1;
      return calls < 3
        ? jsonResponse(
            { error: 1, code: 'service_unavailable', message: 'Retry.' },
            503,
          )
        : jsonResponse({ error: 0, data: [] });
    },
  });

  await client.suggestCities('Austin');

  assert.equal(calls, 3);
  assert.deepEqual(waits, [250, 500]);

  calls = 0;
  const badRequestClient = new AllEventsApiClient('test-key', {
    sleep: async (milliseconds) => {
      waits.push(milliseconds);
    },
    fetchImplementation: async () => {
      calls += 1;
      return jsonResponse(
        { error: 1, code: 'city_not_found', message: 'Invalid City.' },
        400,
      );
    },
  });

  await assert.rejects(
    badRequestClient.suggestCities('Not a city'),
    (error: unknown) =>
      error instanceof AllEventsApiError &&
      error.status === 400 &&
      error.apiCode === 'city_not_found',
  );
  assert.equal(calls, 1);
});
