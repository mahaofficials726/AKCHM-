"use client";
import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import { api } from "./api";
import type { User } from "./types";

export const MODULES = ["dashboard", "approvals", "members", "registrations", "families", "reports", "roles", "settings"] as const;
export const ACTIONS = ["create", "read", "update", "delete", "approve", "reject", "export", "archive", "directApproval", "viewSensitive"] as const;
export type Module = (typeof MODULES)[number];
export type Action = (typeof ACTIONS)[number];
export type PermCode = `${Module}.${Action}`;

type Ctx = {
  user: User | null;
  loading: boolean;
  can: (code: PermCode) => boolean;
  canAny: (...codes: PermCode[]) => boolean;
  reload: () => Promise<void>;
  logout: () => Promise<void>;
};

const AuthCtx = createContext<Ctx | null>(null);

/** UI mirror of server permissions. Never a security boundary: the API enforces every code. */
export function AuthProvider({ children }: { children: React.ReactNode }) {
  const [user, setUser] = useState<User | null>(null);
  const [loading, setLoading] = useState(true);

  const reload = useCallback(async () => {
    try {
      setUser(await api<User>("/auth/me"));
    } catch {
      setUser(null);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void reload();
  }, [reload]);

  const value = useMemo<Ctx>(() => {
    const set = new Set(user?.permissions ?? []);
    const can = (c: PermCode) => !!user && (user.isSuperAdmin || set.has(c));
    return {
      user,
      loading,
      can,
      canAny: (...cs) => cs.some(can),
      reload,
      logout: async () => {
        await fetch("/api/auth/logout", { method: "POST" });
        window.location.href = "/login";
      },
    };
  }, [user, loading, reload]);

  return <AuthCtx.Provider value={value}>{children}</AuthCtx.Provider>;
}

export function useAuth() {
  const c = useContext(AuthCtx);
  if (!c) throw new Error("useAuth outside AuthProvider");
  return c;
}
