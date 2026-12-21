/**
 * Re-mounts on every navigation inside the admin area, so each page gets a short fade-and-rise
 * entrance while the shell (sidebar, header) stays put and keeps its state.
 */
export default function AdminTemplate({ children }: { children: React.ReactNode }) {
  return <div className="anim-page">{children}</div>;
}
