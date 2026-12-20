import { Suspense } from "react";
import { Providers } from "@/components/providers";
import { AdminShell } from "@/components/shell";

function ShellFallback() {
  return <div className="min-h-screen bg-bg" aria-busy="true" />;
}

export default function AdminLayout({ children }: { children: React.ReactNode }) {
  return (
    <Providers>
      {/* The shell reads the pathname and the session at runtime, so it streams after the static shell. */}
      <Suspense fallback={<ShellFallback />}>
        <AdminShell>{children}</AdminShell>
      </Suspense>
    </Providers>
  );
}
