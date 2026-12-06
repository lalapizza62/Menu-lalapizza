<?php
/** Dessins vectoriels des machines (trait, couleur héritée) et icônes d'interface. */

function machine_svg(string $family, string $class = 'machine-svg'): string
{
    $g = match ($family) {
        'rower' => '
          <path d="M6 70h34M100 70h14"/><path d="M22 64v6M108 58l3 12"/>
          <path d="M30 58h82" stroke-width="3"/>
          <circle cx="22" cy="48" r="15"/><circle cx="22" cy="48" r="6"/>
          <path d="M22 33v-4M33 38l3-3M11 38l-3-3"/>
          <path d="M28 36l10-17"/><rect x="34" y="9" width="14" height="10" rx="2"/>
          <path d="M42 56l8-12h6"/><rect x="72" y="49" width="18" height="6" rx="2.5"/>
          <path d="M37 47h-6" stroke-width="3"/>',
        'ski' => '
          <path d="M34 74h52M44 74l6-8M76 74l-6-8"/>
          <rect x="50" y="4" width="20" height="64" rx="4"/>
          <circle cx="60" cy="18" r="7"/><circle cx="60" cy="18" r="2"/>
          <rect x="54" y="32" width="12" height="9" rx="1.5"/>
          <path d="M53 10L40 44M67 10l13 34"/>
          <path d="M37 44v10M83 44v10" stroke-width="4"/>',
        'bike' => '
          <circle cx="30" cy="44" r="20"/><circle cx="30" cy="44" r="4"/>
          <path d="M30 24v40M10 44h40M16 30l28 28M44 30L16 58"/>
          <path d="M34 44l40-4 12 24M74 40l6-18"/>
          <path d="M72 22h16" stroke-width="4"/>
          <path d="M42 26l10-16M58 24l-6-14"/><path d="M48 10h10" stroke-width="3"/>
          <path d="M10 72h28M70 72h34M24 64l-4 8M92 64l4 8"/>',
        'treadmill' => '
          <path d="M8 60c26 10 74 10 100 0"/><path d="M12 66c26 10 66 10 92 0"/>
          <path d="M8 60l4 6M108 60l-4 6"/>
          <path d="M26 64l-12-46M34 64L24 22"/>
          <rect x="6" y="10" width="26" height="10" rx="2"/>
          <path d="M20 26h20" stroke-width="3"/>
          <path d="M18 74h80"/>',
        'strength' => '
          <path d="M20 72h80"/>
          <rect x="34" y="40" width="52" height="28" rx="4"/>
          <circle cx="60" cy="54" r="8"/><circle cx="60" cy="54" r="2"/>
          <path d="M72 40V22"/><rect x="66" y="12" width="14" height="10" rx="2"/>
          <path d="M44 40L38 18"/><path d="M30 16h16" stroke-width="4"/>',
        default => '
          <path d="M18 40h84" stroke-width="4"/>
          <rect x="22" y="24" width="10" height="32" rx="2"/><rect x="88" y="24" width="10" height="32" rx="2"/>
          <rect x="12" y="30" width="8" height="20" rx="2"/><rect x="100" y="30" width="8" height="20" rx="2"/>',
    };
    return '<svg class="' . e($class) . '" viewBox="0 0 120 80" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' . $g . '</svg>';
}

function icon(string $name, int $size = 20): string
{
    $p = match ($name) {
        'calendar' => '<rect x="3" y="4" width="18" height="18" rx="2"/><path d="M16 2v4M8 2v4M3 10h18"/>',
        'history' => '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5M12 7v5l3 3"/>',
        'machine' => '<circle cx="7" cy="14" r="5"/><path d="M12 17h10M7 9l4-6h4"/>',
        'user' => '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
        'users' => '<circle cx="9" cy="8" r="4"/><path d="M2 21a7 7 0 0 1 14 0M16 4a4 4 0 0 1 0 8M22 21a7 7 0 0 0-4-6.3"/>',
        'home' => '<path d="M3 11l9-8 9 8v10a1 1 0 0 1-1 1h-5v-7H9v7H4a1 1 0 0 1-1-1z"/>',
        'logout' => '<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4M16 17l5-5-5-5M21 12H9"/>',
        'inbox' => '<path d="M22 12h-6l-2 3h-4l-2-3H2"/><path d="M5.5 5h13L22 12v6a2 2 0 0 1-2 2H4a2 2 0 0 1-2-2v-6z"/>',
        'image' => '<rect x="3" y="3" width="18" height="18" rx="2"/><circle cx="8.5" cy="8.5" r="1.5"/><path d="M21 15l-5-5L5 21"/>',
        'edit' => '<path d="M12 20h9M16.5 3.5a2.1 2.1 0 0 1 3 3L7 19l-4 1 1-4z"/>',
        'tag' => '<path d="M20.6 13.4l-7.2 7.2a2 2 0 0 1-2.8 0L2 12V2h10l8.6 8.6a2 2 0 0 1 0 2.8z"/><circle cx="7" cy="7" r="1.5"/>',
        'check' => '<path d="M20 6L9 17l-5-5"/>',
        'clock' => '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
        'refresh' => '<path d="M21 12a9 9 0 0 1-15.5 6.2L3 16M3 12a9 9 0 0 1 15.5-6.2L21 8"/><path d="M21 3v5h-5M3 21v-5h5"/>',
        'plus' => '<path d="M12 5v14M5 12h14"/>',
        'phone' => '<path d="M22 16.9v3a2 2 0 0 1-2.2 2 19.8 19.8 0 0 1-8.6-3.1 19.5 19.5 0 0 1-6-6A19.8 19.8 0 0 1 2.1 4.2 2 2 0 0 1 4.1 2h3a2 2 0 0 1 2 1.7c.1.9.4 1.8.7 2.7a2 2 0 0 1-.5 2.1L8 9.8a16 16 0 0 0 6 6l1.3-1.3a2 2 0 0 1 2.1-.4c.9.3 1.8.6 2.7.7a2 2 0 0 1 1.7 2z"/>',
        'mail' => '<rect x="2" y="4" width="20" height="16" rx="2"/><path d="M22 7l-10 6L2 7"/>',
        'pin' => '<path d="M12 22s7-6.2 7-12a7 7 0 0 0-14 0c0 5.8 7 12 7 12z"/><circle cx="12" cy="10" r="2.5"/>',
        'lock' => '<rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
        'chev-l' => '<path d="M15 18l-6-6 6-6"/>',
        'chev-r' => '<path d="M9 18l6-6-6-6"/>',
        'settings' => '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 1 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1a2 2 0 1 1-2.8-2.8l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 1 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1a2 2 0 1 1 2.8-2.8l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 1 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1a2 2 0 1 1 2.8 2.8l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 1 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
        'shield' => '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>',
        'play' => '<path d="M6 4l14 8-14 8z"/>',
        'external' => '<path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6M15 3h6v6M10 14L21 3"/>',
        'trash' => '<path d="M3 6h18M8 6V4h8v2M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/>',
        'doc' => '<path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"/><path d="M14 2v6h6M8 13h8M8 17h5"/>',
        'bank' => '<path d="M3 10l9-6 9 6M5 10v8M9.5 10v8M14.5 10v8M19 10v8M3 21h18"/>',
        'download' => '<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4M7 10l5 5 5-5M12 15V3"/>',
        'list' => '<path d="M8 6h13M8 12h13M8 18h13M3 6h.01M3 12h.01M3 18h.01"/>',
        default => '<circle cx="12" cy="12" r="9"/>',
    };
    return '<svg class="ic" width="' . $size . '" height="' . $size . '" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' . $p . '</svg>';
}
