import { defineSecret } from 'firebase-functions/params';
import { HttpsError, onCall } from 'firebase-functions/v2/https';
import {
  AllEventsApiClient,
  AllEventsApiError,
} from './allEventsApi.js';

const apiKeySecret = defineSecret('AE_API_KEY');
const functionOptions = {
  region: 'us-central1',
  secrets: [apiKeySecret],
  timeoutSeconds: 540,
};

interface CitySearchRequest {
  city: string;
}

interface EventSearchRequest {
  city: string;
  state?: string;
  country: string;
  interests?: string[];
  page?: number;
}

interface EventDetailsRequest {
  eventId: string;
}

export const suggestCities = onCall(functionOptions, async (request) => {
  const city = requireString(
    (request.data as CitySearchRequest | undefined)?.city,
    'city',
  );

  try {
    const response = await createApiClient().suggestCities(city);
    return { data: response.data };
  } catch (error) {
    throw toHttpsError(error);
  }
});

export const listCityEvents = onCall(functionOptions, async (request) => {
  const input = request.data as EventSearchRequest | undefined;
  const city = requireString(input?.city, 'city');
  const country = requireString(input?.country, 'country');
  const state = optionalString(input?.state, 'state');
  const interests = validateInterests(input?.interests);
  const page = validatePage(input?.page);

  try {
    const response = await createApiClient().listEventsByCity({
      city,
      state,
      country,
      interests,
      page,
    });
    return { data: response.data, code: null, message: null };
  } catch (error) {
    if (
      error instanceof AllEventsApiError &&
      ['no_events_found', 'not_in_coverage'].includes(error.apiCode)
    ) {
      return { data: [], code: error.apiCode, message: error.message };
    }
    throw toHttpsError(error);
  }
});

export const getEventDetails = onCall(functionOptions, async (request) => {
  const eventId = requireString(
    (request.data as EventDetailsRequest | undefined)?.eventId,
    'eventId',
  );

  if (!/^\d+$/.test(eventId)) {
    throw new HttpsError('invalid-argument', 'eventId must contain digits only.');
  }

  try {
    const response = await createApiClient().getEvent(eventId);
    return response.data;
  } catch (error) {
    throw toHttpsError(error);
  }
});

function createApiClient(): AllEventsApiClient {
  const apiKey = process.env.AE_API_KEY || apiKeySecret.value();
  if (!apiKey) {
    throw new HttpsError(
      'failed-precondition',
      'AE_API_KEY is not configured for the events function.',
      { code: 'missing_api_key' },
    );
  }
  return new AllEventsApiClient(apiKey);
}

function requireString(value: unknown, field: string): string {
  if (typeof value !== 'string' || value.trim().length === 0) {
    throw new HttpsError('invalid-argument', `${field} is required.`);
  }
  return value.trim();
}

function optionalString(value: unknown, field: string): string | undefined {
  if (value === undefined || value === null || value === '') {
    return undefined;
  }
  if (typeof value !== 'string') {
    throw new HttpsError('invalid-argument', `${field} must be a string.`);
  }
  return value.trim();
}

function validateInterests(value: unknown): string[] {
  if (value === undefined) {
    return [];
  }
  if (
    !Array.isArray(value) ||
    !value.every(
      (interest): interest is string =>
        typeof interest === 'string' &&
        /^[a-z0-9-]+$/.test(interest) &&
        interest.length <= 40,
    ) ||
    value.length > 20
  ) {
    throw new HttpsError(
      'invalid-argument',
      'interests must be up to 20 category slugs.',
    );
  }
  return [...new Set(value)];
}

function validatePage(value: unknown): number {
  if (value === undefined) {
    return 0;
  }
  if (
    typeof value !== 'number' ||
    !Number.isInteger(value) ||
    value < 0 ||
    value > 999
  ) {
    throw new HttpsError('invalid-argument', 'page must be from 0 to 999.');
  }
  return value;
}

function toHttpsError(error: unknown): HttpsError {
  if (error instanceof HttpsError) {
    return error;
  }
  if (error instanceof AllEventsApiError) {
    const functionCode =
      error.status === 429
        ? 'resource-exhausted'
        : error.status >= 500
          ? 'unavailable'
          : error.status >= 400 && error.status < 500
            ? 'failed-precondition'
            : 'failed-precondition';
    return new HttpsError(
      functionCode,
      `${error.apiCode}: ${error.message}`,
      { code: error.apiCode, apiStatus: error.status },
    );
  }
  if (error instanceof Error) {
    return new HttpsError('unavailable', error.message);
  }
  throw error;
}

