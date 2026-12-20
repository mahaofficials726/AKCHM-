// Rich text is stored as Markdown. Raw HTML is removed on the way in and the
// apps render Markdown with HTML disabled, so no script or markup can be
// injected through CMS content.
export function sanitizeMarkdown(input: string): string {
  return input
    .replace(/<\s*(script|style|iframe|object|embed)[^>]*>[\s\S]*?<\s*\/\s*\1\s*>/gi, "")
    .replace(/<\/?[a-z][^>]*>/gi, "")
    .replace(/\]\(\s*javascript:[^)]*\)/gi, "](#)")
    .replace(/\]\(\s*data:[^)]*\)/gi, "](#)")
    .trim();
}

export const plain = (s: string) => s.replace(/<[^>]*>/g, "").trim();

export function slugify(s: string): string {
  return s
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[^\w\s-]/g, "")
    .trim()
    .replace(/[\s_-]+/g, "-")
    .slice(0, 80);
}
