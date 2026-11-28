// ai_service.js
// Serviço de IA Generativa Server-Side (Gemini Interactions API) para o Studio Creator
// Segurança Zero-Trust: lê GEMINI_API_KEY de process.env ou AiConfig (MasterKey-only).

const financialService = require('./financial_service.js');

const DEFAULT_GEMINI_MODEL = 'gemini-4-hydrogen';
const ALLOWED_GEMINI_MODELS = new Set([
  'gemini-4-hydrogen',
  'gemini-4-argon',
  'gemini-4-neon',
  'gemini-4-carbon',
  'gemini-3.5-flash-lite',
  'gemini-3.1-flash-lite',
]);
const FALLBACK_MODEL_CHAIN = [
  'gemini-4-hydrogen',
  'gemini-3.5-flash-lite',
  'gemini-3.1-flash-lite',
];

function normalizeModelName(rawModel) {
  const clean = String(rawModel || '').trim();
  if (ALLOWED_GEMINI_MODELS.has(clean)) {
    return clean;
  }
  return DEFAULT_GEMINI_MODEL;
}

function maskSecretKey(rawKey) {
  const clean = String(rawKey || '').trim();
  if (!clean) return '';
  if (clean.length <= 8) return '****';
  return `${clean.slice(0, 4)}...${clean.slice(-4)}`;
}

async function resolveGeminiConfig() {
  const envKey = String(process.env.GEMINI_API_KEY || '').trim();
  let dbKey = '';
  let dbModel = DEFAULT_GEMINI_MODEL;

  try {
    const q = new Parse.Query('AiConfig');
    q.equalTo('provider', 'gemini');
    const cfg = await q.first({ useMasterKey: true });
    if (cfg) {
      dbKey = String(cfg.get('apiKey') || '').trim();
      dbModel = normalizeModelName(cfg.get('model'));
    }
  } catch (_) {}

  if (envKey) {
    return {
      apiKey: envKey,
      model: dbModel,
      source: 'env',
    };
  }

  if (dbKey) {
    return {
      apiKey: dbKey,
      model: dbModel,
      source: 'db',
    };
  }

  return {
    apiKey: '',
    model: dbModel,
    source: 'none',
  };
}

function extractModelOutputText(interactionPayload) {
  if (!interactionPayload || !Array.isArray(interactionPayload.steps)) {
    return '';
  }

  const outputTexts = [];
  for (const step of interactionPayload.steps) {
    if (!step || step.type !== 'model_output' || !Array.isArray(step.content)) {
      continue;
    }
    for (const part of step.content) {
      if (part && part.type === 'text' && typeof part.text === 'string') {
        outputTexts.push(part.text);
      }
    }
  }

  return outputTexts.join('').trim();
}

function parseJsonSafely(rawText) {
  let clean = String(rawText || '').trim();
  if (clean.startsWith('```')) {
    clean = clean.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/i, '').trim();
  }
  return JSON.parse(clean);
}

async function callGeminiStructured({
  systemInstruction,
  userPrompt,
  schema,
  maxOutputTokens = 4096,
}) {
  const { apiKey, model } = await resolveGeminiConfig();

  if (!apiKey) {
    throw new Parse.Error(
      Parse.Error.SCRIPT_FAILED,
      'Chave Gemini não configurada no servidor. Peça ao administrador para configurar GEMINI_API_KEY no Back4App ou em Painel Admin > Gateways > IA Gemini.'
    );
  }

  const candidateModels = Array.from(
    new Set([model, ...FALLBACK_MODEL_CHAIN])
  );

  let response = null;
  for (let i = 0; i < candidateModels.length; i++) {
    const activeModel = candidateModels[i];
    const body = {
      model: activeModel,
      system_instruction: systemInstruction,
      input: userPrompt,
      store: false,
      generation_config: {
        max_output_tokens: maxOutputTokens,
      },
      response_format: {
        type: 'text',
        mime_type: 'application/json',
        schema,
      },
    };

    response = await financialService.httpRequest(
      'https://generativelanguage.googleapis.com/v1/interactions',
      {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
          'x-goog-api-key': apiKey,
        },
        body,
      }
    );

    if (response && response.ok) {
      break;
    }

    const status = response ? Number(response.status) : 0;
    const isTransientLimit = status === 429 || status === 503 || status === 500 || status === 0;
    if (!isTransientLimit || i === candidateModels.length - 1) {
      break;
    }
  }

  if (!response || !response.ok) {
    const errMsg =
      (response &&
        response.data &&
        response.data.error &&
        response.data.error.message) ||
      (response && response.rawText) ||
      'Falha ao consultar a API Gemini.';
    throw new Parse.Error(
      Parse.Error.INTERNAL_SERVER_ERROR,
      `Erro na IA Gemini (${response ? response.status : 'rede'}): ${errMsg}`
    );
  }

  const rawText = extractModelOutputText(response.data);
  if (!rawText) {
    throw new Parse.Error(
      Parse.Error.INTERNAL_SERVER_ERROR,
      'A IA retornou uma resposta vazia. Tente ajustar seu briefing e tentar novamente.'
    );
  }

  try {
    return parseJsonSafely(rawText);
  } catch (err) {
    throw new Parse.Error(
      Parse.Error.INTERNAL_SERVER_ERROR,
      `Não foi possível interpretar o roteiro JSON gerado pela IA: ${err.message}`
    );
  }
}

module.exports = {
  DEFAULT_GEMINI_MODEL,
  ALLOWED_GEMINI_MODELS,
  normalizeModelName,
  maskSecretKey,
  resolveGeminiConfig,
  callGeminiStructured,
};
