export const ALL_EVENTS_BASE_URL = 'https://developer.allevents.in/v1';

export interface ApiEnvelope<T> {
  data: T;
  error?: number;
  code?: string;
  message?: string;
}

export interface CitySuggestion {
  city: string;
  state: string | null;
  state_name: string | null;
  country: string;
  country_code: string | null;
  latitude: number;
  longitude: number;
  timezone: string | null;
  url: string;
}

export interface AllEventsEvent {
  event_id: string;
  eventname: string;
  event_url: string;
  start_at: string;
  end_at: string;
  start_ts: number;
  end_ts: number;
  timezone: string;
  label: string;
  display: {
    short: string;
    full: string;
  };
  venue: {
    name: string | null;
    full_address: string | null;
    city: string | null;
    state: string | null;
    country: string | null;
  };
  categories: string[];
  thumb_url: string;
  banner_url: string;
  description?: {
    short: string | null;
    text?: string | null;
    html?: string | null;
  };
  tickets: {
    ticket_url: string;
    provider: string | null;
  };
}

export class AllEventsApiError extends Error {
  constructor(
    readonly status: number,
    readonly apiCode: string,
    message: string,
  ) {
    super(message);
    this.name = 'AllEventsApiError';
  }
}

type FetchImplementation = typeof fetch;
type SleepImplementation = (milliseconds: number) => Promise<void>;

interface AllEventsApiOptions {
  fetchImplementation?: FetchImplementation;
  sleep?: SleepImplementation;
  maxRetries?: number;
}

export class AllEventsApiClient {
  private readonly fetchImplementation: FetchImplementation;
  private readonly sleep: SleepImplementation;
  private readonly maxRetries: number;

  constructor(
    private readonly apiKey: string,
    options: AllEventsApiOptions = {},
  ) {
    this.fetchImplementation = options.fetchImplementation ?? fetch;
    this.sleep = options.sleep ?? defaultSleep;
    this.maxRetries = options.maxRetries ?? 2;
  }

  suggestCities(city: string): Promise<ApiEnvelope<CitySuggestion[]>> {
    return this.get('/geo/city_suggestion', { city, cached: true });
  }

  listEventsByCity(input: {
    city: string;
    state?: string;
    country: string;
    interests?: string[];
    page: number;
  }): Promise<ApiEnvelope<AllEventsEvent[]>> {
    const params: Record<string, string | number | boolean> = {
      city: input.city,
      country: input.country,
      page: input.page,
      reqRows: 10,
      cached: true,
    };

    if (input.state) {
      params.state = input.state;
    }

    const interests = input.interests?.filter((interest) => interest.trim());
    if (interests && interests.length > 0) {
      params.category = interests.join(',');
      params.category_op = 'or';
    }

    return this.get('/events/list_es', params);
  }

  getEvent(eventId: string): Promise<ApiEnvelope<AllEventsEvent>> {
    return this.get('/get_event', { event_id: eventId, cached: true });
  }

  private async get<T>(
    path: string,
    params: Record<string, string | number | boolean>,
  ): Promise<ApiEnvelope<T>> {
    const url = new URL(`${ALL_EVENTS_BASE_URL}${path}`);
    for (const [key, value] of Object.entries(params)) {
      url.searchParams.set(key, String(value));
    }

    for (let attempt = 0; ; attempt += 1) {
      const response = await this.fetchImplementation(url, {
        method: 'GET',
        headers: {
          Accept: 'application/json',
          'X-API-Key': this.apiKey,
        },
        signal: AbortSignal.timeout(45_000),
      });

      let body: unknown;
      try {
        body = await response.json();
      } catch {
        if (this.shouldRetry(response.status, attempt)) {
          await this.waitBeforeRetry(response, attempt);
          continue;
        }
        throw new AllEventsApiError(
          response.status,
          defaultCodeForStatus(response.status),
          'AllEvents returned a non-JSON response.',
        );
      }

      const envelope = asEnvelope<T>(body, response.status);

      if (this.shouldRetry(response.status, attempt)) {
        await this.waitBeforeRetry(response, attempt);
        continue;
      }

      if (!response.ok || (envelope.error ?? 0) > 0) {
        throw new AllEventsApiError(
          response.status,
          envelope.code ?? defaultCodeForStatus(response.status),
          envelope.message ?? 'AllEvents returned an unusable result.',
        );
      }

      return envelope;
    }
  }

  private shouldRetry(status: number, attempt: number): boolean {
    return (
      attempt < this.maxRetries &&
      (status === 429 || (status >= 500 && status <= 599))
    );
  }

  private async waitBeforeRetry(
    response: Response,
    attempt: number,
  ): Promise<void> {
    if (response.status === 429) {
      const retryAfter = Number(response.headers.get('Retry-After'));
      const milliseconds =
        Number.isFinite(retryAfter) && retryAfter >= 0
          ? retryAfter * 1000
          : 1000;
      await this.sleep(milliseconds);
      return;
    }

    await this.sleep(250 * 2 ** attempt);
  }
}

function asEnvelope<T>(body: unknown, status: number): ApiEnvelope<T> {
  if (typeof body !== 'object' || body === null || Array.isArray(body)) {
    throw new AllEventsApiError(
      status,
      'invalid_response',
      'AllEvents returned an invalid JSON object.',
    );
  }

  return body as ApiEnvelope<T>;
}

function defaultCodeForStatus(status: number): string {
  if (status === 429) {
    return 'rate_limited';
  }
  if (status >= 500) {
    return 'service_unavailable';
  }
  return 'http_error';
}

function defaultSleep(milliseconds: number): Promise<void> {
  return new Promise((resolve) => setTimeout(resolve, milliseconds));
}
