import Link from "next/link";

export default function NotFound() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-3 px-6 text-center">
      <p className="num font-display text-5xl font-extrabold text-royal">404</p>
      <h1 className="font-display text-2xl font-extrabold">This page does not exist</h1>
      <p className="max-w-md text-sm text-muted">The address may be mistyped or the record may have been removed.</p>
      <Link href="/dashboard" className="mt-2 inline-flex h-10 items-center rounded-[10px] bg-navy px-4 text-sm font-semibold text-white">Go to dashboard</Link>
    </main>
  );
}
