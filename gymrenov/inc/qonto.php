<?php
/**
 * Connexion à Qonto par clé API (identifiant de l'organisation + clé secrète),
 * enregistrées dans Administration → Qonto. Les appels partent du serveur :
 * la clé n'est jamais envoyée au navigateur.
 */

define('QONTO_BASE', getenv('GYMRENOV_QONTO_BASE') ?: 'https://thirdparty.qonto.com/v2');

class QontoError extends Exception
{
    public string $kind;
    public function __construct(string $kind, string $message)
    {
        parent::__construct($message);
        $this->kind = $kind;
    }
}

function qonto_configured(): bool { return setting('qonto_login') !== '' && setting('qonto_secret') !== ''; }

/** Appel brut à l'API REST de Qonto. */
function qonto_request(string $method, string $path, ?array $query = null, ?array $body = null)
{
    if (!qonto_configured()) throw new QontoError('not_configured', 'Clé API Qonto non renseignée.');
    if (!function_exists('curl_init')) throw new QontoError('server', 'L’extension cURL de PHP est désactivée sur l’hébergement.');
    $url = QONTO_BASE . $path;
    if ($query) $url .= '?' . http_build_query($query);
    $ch = curl_init($url);
    $headers = ['Authorization: ' . setting('qonto_login') . ':' . setting('qonto_secret'), 'Accept: application/json'];
    if ($body !== null) $headers[] = 'Content-Type: application/json';
    curl_setopt_array($ch, [
        CURLOPT_CUSTOMREQUEST => $method,
        CURLOPT_RETURNTRANSFER => true,
        CURLOPT_HTTPHEADER => $headers,
        CURLOPT_TIMEOUT => 40,
        CURLOPT_CONNECTTIMEOUT => 10,
    ]);
    if ($body !== null) curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($body, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES));
    $raw = curl_exec($ch);
    $code = (int) curl_getinfo($ch, CURLINFO_RESPONSE_CODE);
    $err = curl_error($ch);
    curl_close($ch);
    if ($raw === false) throw new QontoError($method === 'GET' ? 'unavailable' : 'uncertain', 'Qonto ne répond pas (' . $err . ').');
    $data = $raw === '' ? [] : json_decode($raw, true);
    if ($code === 401 || $code === 403) throw new QontoError('auth', 'Qonto refuse la clé API (identifiant ou clé secrète incorrects, ou droits insuffisants).');
    if ($code >= 500) throw new QontoError($method === 'GET' ? 'unavailable' : 'uncertain', 'Qonto est indisponible pour le moment (erreur ' . $code . ').');
    if ($code >= 400) throw new QontoError('refused', qonto_error_text($data, $raw, $code));
    return is_array($data) ? $data : [];
}

function qonto_error_text($data, string $raw, int $code): string
{
    $parts = [];
    if (is_array($data)) {
        foreach (($data['errors'] ?? []) as $e) {
            if (!is_array($e)) { $parts[] = (string) $e; continue; }
            $src = $e['source']['pointer'] ?? ($e['source']['parameter'] ?? '');
            $parts[] = trim(($e['detail'] ?? $e['title'] ?? $e['code'] ?? '') . ($src ? " ($src)" : ''));
        }
        if (!$parts && isset($data['message'])) $parts[] = (string) $data['message'];
    }
    return ($parts ? implode(' ; ', array_filter($parts)) : mb_substr($raw, 0, 300)) . ' [HTTP ' . $code . ']';
}

/**
 * Mêmes « outils » que ceux de l'ancienne appli (connecteur Qonto de claude.ai),
 * traduits en appels REST. Seuls ceux-ci sont autorisés.
 */
function qonto_tool(string $tool, array $in)
{
    $id = isset($in['id']) ? rawurlencode((string) $in['id']) : '';
    unset($in['id']);
    switch ($tool) {
        case 'list_clients':
            $query = ['per_page' => (int) ($in['per_page'] ?? 20)];
            foreach ((array) ($in['filter'] ?? []) as $k => $v) $query["filter[$k]"] = $v;
            return qonto_request('GET', '/clients', $query);
        case 'create_client':
            return qonto_request('POST', '/clients', null, $in['body'] ?? $in);
        case 'create_quote':
            return qonto_request('POST', '/quotes', null, $in);
        case 'update_quote':
            return qonto_request('PATCH', '/quotes/' . $id, null, $in);
        case 'get_quote':
            return qonto_request('GET', '/quotes/' . $id);
        case 'delete_quote':
            return qonto_request('DELETE', '/quotes/' . $id);
        case 'send_quote':
            return qonto_request('POST', '/quotes/' . $id . '/send', null, $in);
        case 'list_bank_accounts':
            try {
                return qonto_request('GET', '/bank_accounts', ['per_page' => 50]);
            } catch (QontoError $e) {
                if ($e->kind === 'auth' || $e->kind === 'not_configured') throw $e;
                $o = qonto_request('GET', '/organization');
                return ['bank_accounts' => $o['organization']['bank_accounts'] ?? []];
            }
        case 'create_client_invoice':
            return qonto_request('POST', '/client_invoices', null, $in);
        case 'delete_client_invoice':
            return qonto_request('DELETE', '/client_invoices/' . $id);
        case 'organization':
            return qonto_request('GET', '/organization');
    }
    throw new QontoError('refused', 'Action Qonto non prévue : ' . $tool);
}
