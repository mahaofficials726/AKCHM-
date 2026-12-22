"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useRef, useState } from "react";
import {
  BarChart3, ChevronDown, ClipboardCheck, KeyRound, LayoutDashboard, LifeBuoy, LogOut, Megaphone, Menu, PanelLeftClose, PanelLeftOpen,
  Settings, ShieldCheck, UserPlus, Users, UsersRound,
} from "lucide-react";
import { useAuth, type Module } from "@/lib/auth";
import { LogoTile, useOrganization } from "./org";
import { usePresence } from "./overlay";
import { Skeleton, cx } from "./ui";

export const NAV: { module: Module; label: string; href: string; icon: React.ComponentType<{ className?: string }> }[] = [
  { module: "dashboard", label: "Dashboard", href: "/dashboard", icon: LayoutDashboard },
  { module: "approvals", label: "Approvals", href: "/approvals", icon: ClipboardCheck },
  { module: "members", label: "Person Management", href: "/members", icon: Users },
  { module: "registrations", label: "Registrations", href: "/registrations", icon: UserPlus },
  { module: "families", label: "Family Management", href: "/families", icon: UsersRound },
  { module: "reports", label: "Reports", href: "/reports", icon: BarChart3 },
  { module: "roles", label: "Roles & Permissions", href: "/roles", icon: ShieldCheck },
  // App Content is governed by the Settings permissions.
  { module: "settings", label: "App Content", href: "/content", icon: Megaphone },
  { module: "settings", label: "Help & Support", href: "/support", icon: LifeBuoy },
  { module: "settings", label: "Settings", href: "/settings", icon: Settings },
];

function SidebarNav({ collapsed, onNavigate }: { collapsed: boolean; onNavigate?: () => void }) {
  const { can } = useAuth();
  const path = usePathname();
  const org = useOrganization();
  return (
    <div className="flex h-full flex-col bg-navy text-white">
      <div className={cx("flex h-16 shrink-0 items-center gap-3 border-b border-white/10", collapsed ? "justify-center px-2" : "px-5")}>
        <LogoTile org={org} size={36} />
        {!collapsed && (
          <div className="min-w-0">
            <p className="font-display text-[15px] leading-tight font-extrabold">DMST</p>
            <p className="truncate text-xs text-white/70">Admin portal</p>
          </div>
        )}
      </div>
      <nav aria-label="Main" className="flex-1 overflow-y-auto px-3 py-4">
        <ul className="flex flex-col gap-1">
          {NAV.filter((n) => can(`${n.module}.read`)).map((n) => {
            const active = path === n.href || path.startsWith(n.href + "/");
            const Icon = n.icon;
            return (
              <li key={n.href}>
                <Link
                  href={n.href}
                  onClick={onNavigate}
                  aria-current={active ? "page" : undefined}
                  title={collapsed ? n.label : undefined}
                  className={cx(
                    "group/nav flex h-11 items-center gap-3 rounded-[10px] text-[14px] font-medium transition-[background-color,color,box-shadow] duration-200 ease-[var(--ease-out)] active:bg-white/10",
                    collapsed ? "justify-center" : "px-3",
                    active ? "bg-white/12 text-white shadow-[inset_3px_0_0_var(--color-cyan)]" : "text-white/75 hover:bg-white/8 hover:text-white hover:shadow-[inset_3px_0_0_rgba(67,198,217,0.35)]",
                  )}
                >
                  <Icon className={cx("size-[20px] shrink-0 transition-transform duration-200 ease-[var(--ease-out)]", !active && "group-hover/nav:translate-x-0.5")} />
                  {!collapsed && <span className="truncate">{n.label}</span>}
                </Link>
              </li>
            );
          })}
        </ul>
      </nav>
      {!collapsed && org?.footerText && <p className="border-t border-white/10 px-5 py-3 text-xs text-white/60">{org.footerText}</p>}
    </div>
  );
}

function UserMenu() {
  const { user, logout } = useAuth();
  const [open, setOpen] = useState(false);
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const h = (e: MouseEvent) => !ref.current?.contains(e.target as Node) && setOpen(false);
    document.addEventListener("mousedown", h);
    return () => document.removeEventListener("mousedown", h);
  }, []);
  if (!user) return null;
  const initials = user.name.split(/\s+/).map((s) => s[0]).slice(0, 2).join("").toUpperCase();
  return (
    <div ref={ref} className="relative">
      <button
        aria-haspopup="menu"
        aria-expanded={open}
        onClick={() => setOpen((o) => !o)}
        onKeyDown={(e) => e.key === "Escape" && setOpen(false)}
        className="flex items-center gap-2.5 rounded-xl py-1 pr-2 pl-1 transition-colors duration-150 hover:bg-bg"
      >
        <span className="flex size-9 items-center justify-center rounded-full bg-royal/10 text-sm font-bold text-royal">{initials}</span>
        <span className="hidden text-left sm:block">
          <span className="block text-sm leading-tight font-semibold">{user.name}</span>
          <span className="block text-xs text-muted">{user.role.name}</span>
        </span>
        <ChevronDown className={cx("size-4 text-muted transition-transform duration-200 ease-[var(--ease-out)]", open && "rotate-180")} />
      </button>
      {open && (
        <div role="menu" className="anim-pop absolute right-0 z-50 mt-2 w-64 rounded-xl border border-line bg-white p-1.5 shadow-[var(--shadow-raised)]">
          <div className="border-b border-line px-3 py-2.5">
            <p className="text-sm font-semibold">{user.name}</p>
            <p className="truncate text-xs text-muted">{user.email}</p>
            <p className="mt-1 text-xs font-medium text-royal">{user.role.name}</p>
          </div>
          <Link role="menuitem" href="/account/password" onClick={() => setOpen(false)} className="mt-1 flex items-center gap-2 rounded-lg px-3 py-2 text-sm transition-colors duration-150 hover:bg-bg">
            <KeyRound className="size-4 text-muted" /> Change password
          </Link>
          <button role="menuitem" onClick={() => void logout()} className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-sm text-danger transition-colors duration-150 hover:bg-danger/5">
            <LogOut className="size-4" /> Sign out
          </button>
        </div>
      )}
    </div>
  );
}

export function AdminShell({ children }: { children: React.ReactNode }) {
  const { user, loading } = useAuth();
  const [collapsed, setCollapsed] = useState(false);
  const [mobile, setMobile] = useState(false);
  const org = useOrganization();
  const path = usePathname();
  const mobileNav = usePresence(mobile, {}, 240);

  useEffect(() => {
    setCollapsed(localStorage.getItem("dmst.sidebar") === "1");
  }, []);
  useEffect(() => {
    if (!loading && !user) window.location.href = `/login?next=${encodeURIComponent(path)}`;
  }, [loading, user, path]);

  return (
    <div className="flex min-h-screen">
      <a href="#main" className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-[200] focus:rounded focus:bg-white focus:px-3 focus:py-2">Skip to content</a>
      <aside className={cx("no-print sticky top-0 hidden h-screen shrink-0 transition-[width] duration-[250ms] ease-[var(--ease-out)] lg:block", collapsed ? "w-[76px]" : "w-[264px]")}>
        <SidebarNav collapsed={collapsed} />
      </aside>
      {mobileNav.mounted && (
        <div data-state={mobileNav.state} className="anim-backdrop no-print fixed inset-0 z-[70] bg-navy/40 lg:hidden" onClick={() => setMobile(false)}>
          <div data-state={mobileNav.state} className="anim-drawer-left h-full w-[280px]" onClick={(e) => e.stopPropagation()} role="dialog" aria-modal="true" aria-label="Navigation">
            <SidebarNav collapsed={false} onNavigate={() => setMobile(false)} />
          </div>
        </div>
      )}
      <div className="flex min-w-0 flex-1 flex-col">
        <header className="no-print sticky top-0 z-40 flex h-16 items-center gap-2 border-b border-line bg-white px-3 sm:px-5">
          <button aria-label="Open navigation" className="press rounded-lg p-2 text-muted hover:bg-bg hover:text-ink lg:hidden" onClick={() => setMobile(true)}>
            <Menu className="size-5" />
          </button>
          <button
            aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
            className="press hidden rounded-lg p-2 text-muted hover:bg-bg hover:text-ink lg:inline-flex"
            onClick={() => {
              localStorage.setItem("dmst.sidebar", collapsed ? "0" : "1");
              setCollapsed(!collapsed);
            }}
          >
            {collapsed ? <PanelLeftOpen className="size-5" /> : <PanelLeftClose className="size-5" />}
          </button>
          <div className="flex-1" />
          <UserMenu />
        </header>
        <main id="main" className="mx-auto w-full max-w-[1440px] flex-1 px-4 py-5 sm:px-7 sm:py-6">
          {loading || !user ? (
            <div className="anim-fade flex flex-col gap-4" aria-busy>
              <Skeleton className="h-8 w-64" />
              <Skeleton className="h-4 w-96 max-w-full" />
              <Skeleton className="mt-4 h-64 w-full" />
            </div>
          ) : (
            children
          )}
        </main>
        {(org?.footerText || org?.postalAddress) && (
          <footer className="no-print border-t border-line bg-white px-7 py-3 text-xs text-muted">
            <div className="mx-auto flex max-w-[1440px] flex-wrap justify-between gap-2">
              <span>{org?.footerText}</span>
              <span>{org?.postalAddress}</span>
            </div>
          </footer>
        )}
      </div>
    </div>
  );
}

/** Wraps a page that needs `<module>.read` (or any listed code). The API still enforces it. */
export function RequirePerm({ code, children }: { code: Parameters<ReturnType<typeof useAuth>["can"]>[0] | Parameters<ReturnType<typeof useAuth>["can"]>[0][]; children: React.ReactNode }) {
  const { canAny } = useAuth();
  const codes = Array.isArray(code) ? code : [code];
  if (!canAny(...codes)) return <Forbidden />;
  return <>{children}</>;
}

export function Forbidden() {
  return (
    <div className="flex flex-col items-center gap-3 py-20 text-center">
      <div className="flex size-14 items-center justify-center rounded-full bg-danger/10 text-danger"><ShieldCheck className="size-7" /></div>
      <h1 className="font-display text-2xl font-extrabold">You do not have access to this page</h1>
      <p className="max-w-md text-sm text-muted">Your role does not include this module. Ask an administrator to grant the permission, then sign in again.</p>
      <Link href="/dashboard" className="mt-2 text-sm font-semibold text-royal underline">Go to dashboard</Link>
    </div>
  );
}

export function PageHeader({ title, subtitle, crumbs = [], actions }: { title: string; subtitle?: React.ReactNode; crumbs?: { label: string; href?: string }[]; actions?: React.ReactNode }) {
  return (
    <div className="mb-5 flex flex-col gap-3">
      {crumbs.length > 1 && (
        <nav aria-label="Breadcrumb" className="no-print">
          <ol className="flex flex-wrap items-center gap-1.5 text-[13px] text-muted">
            {crumbs.map((c, i) => (
              <li key={i} className="flex items-center gap-1.5">
                {i > 0 && <span aria-hidden>/</span>}
                {c.href ? <Link href={c.href} className="transition-colors duration-150 hover:text-ink hover:underline">{c.label}</Link> : <span aria-current="page" className="text-ink">{c.label}</span>}
              </li>
            ))}
          </ol>
        </nav>
      )}
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0">
          <h1 className="font-display text-[22px] leading-tight font-extrabold sm:text-[24px]">{title}</h1>
          {subtitle && <div className="mt-1 text-sm text-muted">{subtitle}</div>}
        </div>
        {actions && <div className="no-print flex flex-wrap items-center gap-2">{actions}</div>}
      </div>
    </div>
  );
}
