const paths: Record<string, string> = {
  home: '<path d="m3 10 9-7 9 7v10h-6v-6H9v6H3z"/>',
  search: '<circle cx="10.5" cy="10.5" r="6.5"/><path d="m16 16 5 5"/>',
  catalog:
    '<rect x="3" y="3" width="7" height="7" rx="2"/><rect x="14" y="3" width="7" height="7" rx="2"/><rect x="3" y="14" width="7" height="7" rx="2"/><rect x="14" y="14" width="7" height="7" rx="2"/>',
  watching:
    '<rect x="3" y="4" width="18" height="16" rx="3"/><path d="m10 8 6 4-6 4z"/>',
  heart:
    '<path d="M20.8 8.6c0 4.2-8.8 10.1-8.8 10.1S3.2 12.8 3.2 8.6c0-5 6-6.2 8.8-1.8 2.8-4.4 8.8-3.2 8.8 1.8z"/>',
  settings:
    '<circle cx="12" cy="12" r="3"/><path d="m12 2 2.2 3.7 4.3.4 1.4 3.1-1.9 3.8 1.9 3.8-1.4 3.1-4.3.4L12 24l-2.2-3.7-4.3-.4-1.4-3.1L6 13 4.1 9.2l1.4-3.1 4.3-.4z" transform="translate(1 0) scale(.92)"/>',
  play: '<path d="m8 4 12 8-12 8z" fill="currentColor" stroke="none"/>',
  pause: '<path d="M9 5v14M15 5v14" stroke-width="4"/>',
  back: '<path d="m14 5-7 7 7 7"/>',
  next: '<path d="m7 5 10 7-10 7zM19 5v14"/>',
  close: '<path d="m6 6 12 12M18 6 6 18"/>',
  cast: '<path d="M3 8V4h18v14h-5M3 18a3 3 0 0 1 3 3M3 13a8 8 0 0 1 8 8M3 9a12 12 0 0 1 12 12"/>',
  fullscreen: '<path d="M8 4H4v4m12-4h4v4M4 16v4h4m12-4v4h-4"/>',
  pip: '<rect x="3" y="4" width="18" height="16" rx="2"/><rect x="11" y="12" width="7" height="5" rx="1"/>',
  volume:
    '<path d="M3 9v6h4l5 4V5L7 9zM16 9a4 4 0 0 1 0 6m2-9a8 8 0 0 1 0 12"/>',
  film: '<rect x="4" y="3" width="16" height="18" rx="2"/><path d="M8 3v18M16 3v18M4 9h4m-4 6h4m8-6h4m-4 6h4"/>',
  refresh: '<path d="M20 11a8 8 0 1 0-2 6m2-11v5h-5"/>',
  trash: '<path d="M4 6h16M9 6V3h6v3M6 6l1 15h10l1-15M10 10v7m4-7v7"/>',
  check: '<path d="m5 12 5 5 9-10"/>',
  arrow: '<path d="M4 12h15m-6-6 6 6-6 6"/>',
};
export function icon(name: string, size = 20) {
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths[name] || paths.film}</svg>`;
}
