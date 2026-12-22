"use client";
import { useEffect, useState } from "react";
import { ExternalLink, FileText, ImagePlus, Megaphone, Pencil, Pin, Plus, Trash2, X, HandHeart } from "lucide-react";
import { ConfirmDialog, Modal, useToast } from "@/components/overlay";
import { PageHeader, RequirePerm } from "@/components/shell";
import { Button, Card, EmptyState, ErrorState, IconButton, Input, Select, Skeleton, StatusBadge, Switch, Tabs, Textarea, cx } from "@/components/ui";
import { ApiError, api, errMsg } from "@/lib/api";
import { useAuth } from "@/lib/auth";
import { useApi } from "@/lib/hooks";

/**
 * App Content: what people see in the mobile app.
 * Announcements (up to 3 images each), Services, the Home page
 * (slider, About Us, Vision, Mission) and the pages listed under Profile
 * (Terms & Conditions, Privacy Policy, links). Saved changes show in the app at once.
 */

type Tab = "announcements" | "services" | "home" | "pages";
type Kn = Record<string, string | string[] | undefined>;
type AppPage = { id: string; slug: string; title: string; content: string; linkUrl: string | null; sortOrder: number; published: boolean; updatedAt: string; kn?: Kn };
type Img = { key: string; url: string };

type Announcement = {
  id: string; title: string; body: string; images: string[]; imageUrls: string[];
  eventDate: string | null; location: string | null;
  pinned: boolean; published: boolean; publishedAt: string; kn?: Kn;
};
type Service = {
  id: string; slug: string; title: string; shortDescription: string; description: string | null; categoryName: string | null;
  icon: string | null; image: string | null; imageUrl: string | null; benefits: string[]; eligibility: string[]; documents: string[];
  instructions: string | null; contactName: string | null; contactPhone: string | null; contactEmail: string | null;
  sortOrder: number; published: boolean; kn?: Kn;
};
type Slide = { title: string; body: string; titleKn?: string; bodyKn?: string; image: string | null; imageUrl: string | null };
type Home = {
  slides: Slide[];
  aboutBody: string | null; aboutImage: string | null; aboutImageUrl: string | null;
  visionTitle: string | null; visionBody: string | null; visionImage: string | null; visionImageUrl: string | null;
  missionTitle: string | null; missionBody: string | null; missionImage: string | null; missionImageUrl: string | null;
  kn?: Kn;
};

const ICONS = [
  ["", "Choose automatically"], ["school", "Education"], ["health", "Health"], ["work", "Employment"], ["savings", "Self-employment"],
  ["volunteer_activism", "Welfare"], ["groups", "Community"], ["family_restroom", "Family"], ["favorite", "Marriage"],
  ["home", "Housing"], ["gavel", "Legal"], ["elderly", "Senior citizens"], ["celebration", "Events"],
].map(([value, label]) => ({ value, label }));

const date = (iso: string) => new Date(iso).toLocaleDateString("en-IN", { day: "2-digit", month: "short", year: "numeric" });
const toLines = (v: string) => v.split("\n").map((s) => s.trim()).filter(Boolean);

/* ---------------- Kannada ---------------- */
// Every text the app shows has a Kannada version. The app shows it when the
// person has chosen Kannada; an empty Kannada field shows the English text.

type Lang = "en" | "kn";
const knText = (kn: Kn | undefined, k: string) => { const v = kn?.[k]; return typeof v === "string" ? v : ""; };
const knLines = (kn: Kn | undefined, k: string) => { const v = kn?.[k]; return Array.isArray(v) ? v.join("\n") : ""; };
const KN_HELP = "Shown when the app is in Kannada. Left empty, the app shows the English text.";
/** Whether any field error belongs to the Kannada version. */
const knError = (fields: Record<string, string>) => Object.keys(fields).some((k) => k.startsWith("kn.") || /Kn$/.test(k));

function LangTabs({ value, onChange }: { value: Lang; onChange: (v: Lang) => void }) {
  return <Tabs label="Language of the text" value={value} onChange={onChange} tabs={[{ value: "en", label: "English" }, { value: "kn", label: "ಕನ್ನಡ Kannada" }]} />;
}

export default function ContentPage() {
  return (
    <RequirePerm code="settings.read">
      <ContentScreen />
    </RequirePerm>
  );
}

function ContentScreen() {
  const [tab, setTabState] = useState<Tab>(() => {
    const t = typeof window !== "undefined" ? new URLSearchParams(window.location.search).get("tab") : null;
    return t === "services" || t === "home" || t === "pages" ? t : "announcements";
  });
  const setTab = (t: Tab) => {
    setTabState(t);
    window.history.replaceState(null, "", `?tab=${t}`);
  };
  return (
    <>
      <PageHeader title="App Content" subtitle="Announcements, services, home page and profile pages shown in the mobile app." crumbs={[{ label: "App Content" }]} />
      <div className="mb-5">
        <Tabs label="Content sections" value={tab} onChange={setTab} tabs={[{ value: "announcements", label: "Announcements" }, { value: "services", label: "Services" }, { value: "home", label: "Home page" }, { value: "pages", label: "Profile pages" }]} />
      </div>
      {tab === "announcements" ? <Announcements /> : tab === "services" ? <Services /> : tab === "pages" ? <Pages /> : <HomeForm />}
    </>
  );
}

/* ---------------- Image upload ---------------- */

async function uploadImage(file: File): Promise<Img> {
  if (file.size > 2 * 1024 * 1024) throw new Error("The image is larger than 2 MB. Choose a smaller file.");
  const fd = new FormData();
  fd.append("file", file);
  return api<Img>("/content/images", { form: fd });
}

/** Thumbnails with remove buttons and an "Add image" tile, up to `max` images. */
function ImagePicker({ label, help, value, onChange, max = 1, disabled }: { label: string; help?: string; value: Img[]; onChange: (v: Img[]) => void; max?: number; disabled?: boolean }) {
  const toast = useToast();
  const [busy, setBusy] = useState(false);
  const add = async (files: FileList | null) => {
    const picked = Array.from(files ?? []).slice(0, max - value.length);
    if (!picked.length) return;
    setBusy(true);
    try {
      const done: Img[] = [];
      for (const f of picked) done.push(await uploadImage(f));
      onChange([...value, ...done]);
    } catch (e) {
      toast(errMsg(e), "error");
    } finally {
      setBusy(false);
    }
  };
  return (
    <div className="flex flex-col gap-1.5">
      <p className="text-[13px] font-semibold text-ink">{label}</p>
      <div className="flex flex-wrap gap-3">
        {value.map((img, i) => (
          <div key={img.key} className="relative size-24 overflow-hidden rounded-xl border border-line bg-bg">
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src={img.url} alt={`${label} ${i + 1}`} className="size-full object-cover" />
            {!disabled && (
              <button type="button" aria-label={`Remove image ${i + 1}`} onClick={() => onChange(value.filter((_, j) => j !== i))} className="absolute top-1 right-1 flex size-6 items-center justify-center rounded-full bg-navy/80 text-white hover:bg-navy">
                <X className="size-3.5" />
              </button>
            )}
          </div>
        ))}
        {value.length < max && !disabled && (
          <label className={cx("flex size-24 cursor-pointer flex-col items-center justify-center gap-1 rounded-xl border border-dashed border-navy/30 text-xs font-semibold text-muted focus-within:ring-2 focus-within:ring-royal hover:border-navy hover:text-ink", busy && "pointer-events-none opacity-60")}>
            <ImagePlus className="size-5" aria-hidden />
            {busy ? "Uploading…" : "Add image"}
            <input type="file" accept="image/png,image/jpeg,image/webp" multiple={max - value.length > 1} className="sr-only" onChange={(e) => { const f = e.target.files; void add(f); e.target.value = ""; }} />
          </label>
        )}
      </div>
      <p className="text-xs text-muted">{help ?? `JPG, PNG or WebP, up to 2 MB${max > 1 ? ` each. Up to ${max} images.` : "."}`}</p>
    </div>
  );
}

const img = (key: string | null, url: string | null): Img[] => (key && url ? [{ key, url }] : []);

/* ---------------- Announcements ---------------- */

function Announcements() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload } = useApi<{ items: Announcement[] }>("/content/announcements");
  const [edit, setEdit] = useState<Announcement | "new" | null>(null);
  const [del, setDel] = useState<Announcement | null>(null);

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!data) return <Skeleton className="h-80 w-full" />;
  return (
    <>
      <Card
        title="Announcements"
        action={can("settings.create") && <Button variant="primary" size="sm" icon={<Plus className="size-4" />} onClick={() => setEdit("new")}>New announcement</Button>}
        bodyClass="p-0"
      >
        {data.items.length === 0 ? (
          <EmptyState icon={<Megaphone className="size-6" aria-hidden />} title="No announcements yet" body="Post an announcement with up to 3 images. It appears on the app's home page." />
        ) : (
          <ul className="divide-y divide-line">
            {data.items.map((a) => (
              <li key={a.id} className="flex items-start gap-4 px-5 py-4">
                <div className="flex shrink-0 gap-1.5">
                  {a.imageUrls.length === 0 ? (
                    <div className="flex size-16 items-center justify-center rounded-xl bg-bg text-muted"><Megaphone className="size-5" aria-hidden /></div>
                  ) : (
                    a.imageUrls.map((u, i) => (
                      // eslint-disable-next-line @next/next/no-img-element
                      <img key={u} src={u} alt={`Image ${i + 1} of ${a.title}`} className="size-16 rounded-xl border border-line object-cover" />
                    ))
                  )}
                </div>
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <p className="font-semibold">{a.title}</p>
                    {a.pinned && <span className="inline-flex items-center gap-1 rounded-full bg-royal/10 px-2 py-0.5 text-xs font-semibold text-royal"><Pin className="size-3" aria-hidden /> Pinned</span>}
                    <StatusBadge tone={a.published ? "success" : "neutral"} label={a.published ? "Published" : "Hidden"} />
                  </div>
                  <p className="mt-1 line-clamp-2 text-sm text-muted">{a.body}</p>
                  <p className="mt-1.5 text-xs text-muted">
                    {a.eventDate ? `Event ${date(a.eventDate)}` : `Posted ${date(a.publishedAt)}`}{a.location ? ` · ${a.location}` : ""} · {a.imageUrls.length} {a.imageUrls.length === 1 ? "image" : "images"}
                  </p>
                </div>
                <div className="flex shrink-0 gap-1">
                  {can("settings.update") && <IconButton label={`Edit ${a.title}`} onClick={() => setEdit(a)}><Pencil className="size-4" /></IconButton>}
                  {can("settings.delete") && <IconButton label={`Delete ${a.title}`} onClick={() => setDel(a)}><Trash2 className="size-4" /></IconButton>}
                </div>
              </li>
            ))}
          </ul>
        )}
      </Card>
      {edit && <AnnouncementModal item={edit === "new" ? null : edit} onClose={() => setEdit(null)} onSaved={() => { setEdit(null); reload(); }} />}
      <ConfirmDialog open={!!del} onClose={() => setDel(null)} danger title="Delete this announcement?" body={del?.title} confirmLabel="Delete announcement"
        onConfirm={async () => { await api(`/content/announcements/${del!.id}`, { method: "DELETE" }); toast("Announcement deleted"); reload(); }} />
    </>
  );
}

function AnnouncementModal({ item, onClose, onSaved }: { item: Announcement | null; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({ title: item?.title ?? "", body: item?.body ?? "", eventDate: item?.eventDate ?? "", location: item?.location ?? "", pinned: item?.pinned ?? false, published: item?.published ?? true });
  const [kn, setKn] = useState({ title: knText(item?.kn, "title"), body: knText(item?.kn, "body"), location: knText(item?.kn, "location") });
  const [lang, setLang] = useState<Lang>("en");
  const [images, setImages] = useState<Img[]>(() => (item?.images ?? []).map((key, i) => ({ key, url: item!.imageUrls[i] })));
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const save = async () => {
    setBusy(true);
    setFields({});
    try {
      const body = { ...v, kn, images: images.map((i) => i.key) };
      if (item) await api(`/content/announcements/${item.id}`, { method: "PATCH", body });
      else await api("/content/announcements", { body });
      toast(item ? "Announcement updated" : "Announcement posted");
      onSaved();
    } catch (e) {
      if (e instanceof ApiError) { setFields(e.fields); if (knError(e.fields)) setLang("kn"); }
      toast(errMsg(e), "error");
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open onClose={onClose} title={item ? "Edit announcement" : "New announcement"} width="max-w-xl"
      footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} onClick={save}>{item ? "Save changes" : "Post announcement"}</Button></>}>
      <div className="flex flex-col gap-4">
        <LangTabs value={lang} onChange={setLang} />
        {lang === "en" ? (
          <>
            <Input label="Title" required maxLength={160} value={v.title} error={fields.title} onChange={(e) => setV({ ...v, title: e.target.value })} />
            <Textarea label="Announcement" required rows={5} maxLength={5000} value={v.body} error={fields.body} onChange={(e) => setV({ ...v, body: e.target.value })} help="The first line or two appear on the card in the app." />
          </>
        ) : (
          <>
            <Input label="Title in Kannada" lang="kn" maxLength={160} value={kn.title} error={fields["kn.title"]} onChange={(e) => setKn({ ...kn, title: e.target.value })} help={KN_HELP} />
            <Textarea label="Announcement in Kannada" lang="kn" rows={5} maxLength={5000} value={kn.body} error={fields["kn.body"]} onChange={(e) => setKn({ ...kn, body: e.target.value })} />
          </>
        )}
        <div className="grid gap-4 sm:grid-cols-2">
          <Input label="Event date" type="date" value={v.eventDate} error={fields.eventDate} onChange={(e) => setV({ ...v, eventDate: e.target.value })} help="Optional. Shown on the card; the posting date is used otherwise." />
          {lang === "en" ? (
            <Input label="Place" maxLength={80} placeholder="e.g. Bengaluru" value={v.location} error={fields.location} onChange={(e) => setV({ ...v, location: e.target.value })} help="Optional. Shown next to the date." />
          ) : (
            <Input label="Place in Kannada" lang="kn" maxLength={80} placeholder="ಉದಾ. ಬೆಂಗಳೂರು" value={kn.location} error={fields["kn.location"]} onChange={(e) => setKn({ ...kn, location: e.target.value })} />
          )}
        </div>
        <ImagePicker label="Images" max={3} value={images} onChange={setImages} />
        {fields.images && <p role="alert" className="text-xs font-medium text-danger">{fields.images}</p>}
        <div className="flex flex-wrap gap-x-8 gap-y-3">
          <label className="flex items-center gap-3 text-sm"><Switch label="Pin to the top" checked={v.pinned} onChange={(pinned) => setV({ ...v, pinned })} /> Pin to the top</label>
          <label className="flex items-center gap-3 text-sm"><Switch label="Show in the app" checked={v.published} onChange={(published) => setV({ ...v, published })} /> Show in the app</label>
        </div>
      </div>
    </Modal>
  );
}

/* ---------------- Services ---------------- */

function Services() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload } = useApi<{ items: Service[] }>("/content/services");
  const [edit, setEdit] = useState<Service | "new" | null>(null);
  const [del, setDel] = useState<Service | null>(null);

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!data) return <Skeleton className="h-80 w-full" />;
  return (
    <>
      <Card
        title="Services"
        action={can("settings.create") && <Button variant="primary" size="sm" icon={<Plus className="size-4" />} onClick={() => setEdit("new")}>New service</Button>}
        bodyClass="p-0"
      >
        {data.items.length === 0 ? (
          <EmptyState icon={<HandHeart className="size-6" aria-hidden />} title="No services yet" body="Add the services your organisation offers. They appear on the app's Services page." />
        ) : (
          <ul className="divide-y divide-line">
            {data.items.map((s) => (
              <li key={s.id} className="flex items-start gap-4 px-5 py-4">
                {s.imageUrl ? (
                  // eslint-disable-next-line @next/next/no-img-element
                  <img src={s.imageUrl} alt="" className="size-16 shrink-0 rounded-xl border border-line object-cover" />
                ) : (
                  <div className="flex size-16 shrink-0 items-center justify-center rounded-xl bg-bg text-muted"><HandHeart className="size-5" aria-hidden /></div>
                )}
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <p className="font-semibold">{s.title}</p>
                    <StatusBadge tone={s.published ? "success" : "neutral"} label={s.published ? "Published" : "Hidden"} />
                  </div>
                  <p className="mt-1 line-clamp-2 text-sm text-muted">{s.shortDescription}</p>
                  {s.categoryName && <p className="mt-1.5 text-xs text-muted">{s.categoryName}</p>}
                </div>
                <div className="flex shrink-0 gap-1">
                  {can("settings.update") && <IconButton label={`Edit ${s.title}`} onClick={() => setEdit(s)}><Pencil className="size-4" /></IconButton>}
                  {can("settings.delete") && <IconButton label={`Delete ${s.title}`} onClick={() => setDel(s)}><Trash2 className="size-4" /></IconButton>}
                </div>
              </li>
            ))}
          </ul>
        )}
      </Card>
      {edit && <ServiceModal item={edit === "new" ? null : edit} onClose={() => setEdit(null)} onSaved={() => { setEdit(null); reload(); }} />}
      <ConfirmDialog open={!!del} onClose={() => setDel(null)} danger title="Delete this service?" body={del?.title} confirmLabel="Delete service"
        onConfirm={async () => { await api(`/content/services/${del!.id}`, { method: "DELETE" }); toast("Service deleted"); reload(); }} />
    </>
  );
}

function ServiceModal({ item, onClose, onSaved }: { item: Service | null; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [v, setV] = useState({
    title: item?.title ?? "", shortDescription: item?.shortDescription ?? "", description: item?.description ?? "", category: item?.categoryName ?? "",
    icon: item?.icon ?? "", benefits: (item?.benefits ?? []).join("\n"), eligibility: (item?.eligibility ?? []).join("\n"), documents: (item?.documents ?? []).join("\n"),
    instructions: item?.instructions ?? "", contactName: item?.contactName ?? "", contactPhone: item?.contactPhone ?? "", contactEmail: item?.contactEmail ?? "",
    published: item?.published ?? true,
  });
  const [kn, setKn] = useState({
    title: knText(item?.kn, "title"), shortDescription: knText(item?.kn, "shortDescription"), description: knText(item?.kn, "description"), category: knText(item?.kn, "category"),
    benefits: knLines(item?.kn, "benefits"), eligibility: knLines(item?.kn, "eligibility"), documents: knLines(item?.kn, "documents"), instructions: knText(item?.kn, "instructions"),
  });
  const [lang, setLang] = useState<Lang>("en");
  const [image, setImage] = useState<Img[]>(() => img(item?.image ?? null, item?.imageUrl ?? null));
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const set = (k: keyof typeof v) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement>) => setV({ ...v, [k]: e.target.value });
  const setK = (k: keyof typeof kn) => (e: React.ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => setKn({ ...kn, [k]: e.target.value });
  const save = async () => {
    setBusy(true);
    setFields({});
    try {
      const body = {
        ...v, benefits: toLines(v.benefits), eligibility: toLines(v.eligibility), documents: toLines(v.documents), image: image[0]?.key ?? null,
        kn: { ...kn, benefits: toLines(kn.benefits), eligibility: toLines(kn.eligibility), documents: toLines(kn.documents) },
      };
      if (item) await api(`/content/services/${item.id}`, { method: "PATCH", body });
      else await api("/content/services", { body });
      toast(item ? "Service updated" : "Service added");
      onSaved();
    } catch (e) {
      if (e instanceof ApiError) { setFields(e.fields); if (knError(e.fields)) setLang("kn"); }
      toast(errMsg(e), "error");
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open onClose={onClose} title={item ? "Edit service" : "New service"} width="max-w-2xl"
      footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} onClick={save}>{item ? "Save changes" : "Add service"}</Button></>}>
      <div className="flex flex-col gap-4">
        <LangTabs value={lang} onChange={setLang} />
        {lang === "en" ? (
          <>
            <div className="grid gap-4 sm:grid-cols-2">
              <Input label="Service name" required maxLength={120} value={v.title} error={fields.title} onChange={set("title")} />
              <Input label="Category" maxLength={80} value={v.category} error={fields.category} onChange={set("category")} help="Optional, e.g. Education" />
            </div>
            <Textarea label="Short description" required rows={2} maxLength={240} value={v.shortDescription} error={fields.shortDescription} onChange={set("shortDescription")} help="Shown on the service card." />
            <Textarea label="Full description" rows={4} maxLength={5000} value={v.description} error={fields.description} onChange={set("description")} />
          </>
        ) : (
          <>
            <p className="rounded-xl bg-bg px-4 py-3 text-sm text-muted">{KN_HELP}</p>
            <div className="grid gap-4 sm:grid-cols-2">
              <Input label="Service name in Kannada" lang="kn" maxLength={120} value={kn.title} error={fields["kn.title"]} onChange={setK("title")} />
              <Input label="Category in Kannada" lang="kn" maxLength={80} value={kn.category} error={fields["kn.category"]} onChange={setK("category")} />
            </div>
            <Textarea label="Short description in Kannada" lang="kn" rows={2} maxLength={240} value={kn.shortDescription} error={fields["kn.shortDescription"]} onChange={setK("shortDescription")} />
            <Textarea label="Full description in Kannada" lang="kn" rows={4} maxLength={5000} value={kn.description} error={fields["kn.description"]} onChange={setK("description")} />
          </>
        )}
        <div className="grid gap-4 sm:grid-cols-2">
          <ImagePicker label="Image" value={image} onChange={setImage} />
          <Select label="Icon" value={v.icon} onChange={set("icon")} options={ICONS} help="Used when no image is uploaded." />
        </div>
        {lang === "en" ? (
          <>
            <div className="grid gap-4 sm:grid-cols-3">
              <Textarea label="Benefits" rows={4} value={v.benefits} error={fields.benefits} onChange={set("benefits")} help="One per line." />
              <Textarea label="Who can apply" rows={4} value={v.eligibility} error={fields.eligibility} onChange={set("eligibility")} help="One per line." />
              <Textarea label="Documents needed" rows={4} value={v.documents} error={fields.documents} onChange={set("documents")} help="One per line." />
            </div>
            <Textarea label="How to apply" rows={3} maxLength={3000} value={v.instructions} error={fields.instructions} onChange={set("instructions")} />
          </>
        ) : (
          <>
            <div className="grid gap-4 sm:grid-cols-3">
              <Textarea label="Benefits in Kannada" lang="kn" rows={4} value={kn.benefits} error={fields["kn.benefits"]} onChange={setK("benefits")} help="One per line." />
              <Textarea label="Who can apply, in Kannada" lang="kn" rows={4} value={kn.eligibility} error={fields["kn.eligibility"]} onChange={setK("eligibility")} help="One per line." />
              <Textarea label="Documents needed, in Kannada" lang="kn" rows={4} value={kn.documents} error={fields["kn.documents"]} onChange={setK("documents")} help="One per line." />
            </div>
            <Textarea label="How to apply, in Kannada" lang="kn" rows={3} maxLength={3000} value={kn.instructions} error={fields["kn.instructions"]} onChange={setK("instructions")} />
          </>
        )}
        <div className="grid gap-4 sm:grid-cols-3">
          <Input label="Contact name" maxLength={120} value={v.contactName} error={fields.contactName} onChange={set("contactName")} />
          <Input label="Contact phone" maxLength={30} value={v.contactPhone} error={fields.contactPhone} onChange={set("contactPhone")} />
          <Input label="Contact email" type="email" maxLength={160} value={v.contactEmail} error={fields.contactEmail} onChange={set("contactEmail")} />
        </div>
        <label className="flex items-center gap-3 text-sm"><Switch label="Show in the app" checked={v.published} onChange={(published) => setV({ ...v, published })} /> Show in the app</label>
      </div>
    </Modal>
  );
}

/* ---------------- Home page ---------------- */

type SlideForm = { title: string; body: string; titleKn: string; bodyKn: string; image: Img[] };
type HomeKn = { aboutBody: string; visionTitle: string; visionBody: string; missionTitle: string; missionBody: string };
type HomeFormState = {
  slides: SlideForm[];
  kn: HomeKn;
  aboutBody: string; aboutImage: Img[];
  visionTitle: string; visionBody: string; visionImage: Img[];
  missionTitle: string; missionBody: string; missionImage: Img[];
};

const toForm = (h: Home): HomeFormState => ({
  slides: h.slides.map((s) => ({ title: s.title, body: s.body, titleKn: s.titleKn ?? "", bodyKn: s.bodyKn ?? "", image: img(s.image, s.imageUrl) })),
  kn: {
    aboutBody: knText(h.kn, "aboutBody"), visionTitle: knText(h.kn, "visionTitle"), visionBody: knText(h.kn, "visionBody"),
    missionTitle: knText(h.kn, "missionTitle"), missionBody: knText(h.kn, "missionBody"),
  },
  aboutBody: h.aboutBody ?? "", aboutImage: img(h.aboutImage, h.aboutImageUrl),
  visionTitle: h.visionTitle ?? "", visionBody: h.visionBody ?? "", visionImage: img(h.visionImage, h.visionImageUrl),
  missionTitle: h.missionTitle ?? "", missionBody: h.missionBody ?? "", missionImage: img(h.missionImage, h.missionImageUrl),
});

function HomeForm() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload, setData } = useApi<Home>("/content/home");
  const [v, setV] = useState<HomeFormState | null>(null);
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const [lang, setLang] = useState<Lang>("en");
  const canUpdate = can("settings.update");

  useEffect(() => {
    if (data) setV(toForm(data));
  }, [data]);

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!v) return <Skeleton className="h-96 w-full" />;

  const patch = (p: Partial<HomeFormState>) => setV({ ...v, ...p });
  const setSlide = (i: number, p: Partial<SlideForm>) => patch({ slides: v.slides.map((s, j) => (j === i ? { ...s, ...p } : s)) });
  const setKn = (p: Partial<HomeKn>) => patch({ kn: { ...v.kn, ...p } });
  const kn = lang === "kn";
  const save = async () => {
    setBusy(true);
    setFields({});
    try {
      const saved = await api<Home>("/content/home", {
        method: "PUT",
        body: {
          slides: v.slides.map((s) => ({ title: s.title, body: s.body, titleKn: s.titleKn, bodyKn: s.bodyKn, image: s.image[0]?.key ?? null })),
          kn: v.kn,
          aboutBody: v.aboutBody, aboutImage: v.aboutImage[0]?.key ?? null,
          visionTitle: v.visionTitle, visionBody: v.visionBody, visionImage: v.visionImage[0]?.key ?? null,
          missionTitle: v.missionTitle, missionBody: v.missionBody, missionImage: v.missionImage[0]?.key ?? null,
        },
      });
      setData(saved);
      toast("Home page saved");
    } catch (e) {
      if (e instanceof ApiError) { setFields(e.fields); if (knError(e.fields)) setLang("kn"); }
      toast(errMsg(e), "error");
    } finally {
      setBusy(false);
    }
  };

  return (
    <div className="flex flex-col gap-5">
      <Card>
        <div className="flex flex-col gap-3">
          <LangTabs value={lang} onChange={setLang} />
          <p className="text-sm text-muted">{kn ? KN_HELP : "Write the English text here, then switch to ಕನ್ನಡ Kannada to enter the same text in Kannada."}</p>
        </div>
      </Card>
      <Card title="About Us">
        <div className="grid gap-5 md:grid-cols-[auto_1fr]">
          <ImagePicker label="About image" value={v.aboutImage} onChange={(aboutImage) => patch({ aboutImage })} disabled={!canUpdate} />
          {kn ? (
            <Textarea label="About text in Kannada" lang="kn" rows={6} maxLength={2000} value={v.kn.aboutBody} error={fields["kn.aboutBody"]} disabled={!canUpdate} onChange={(e) => setKn({ aboutBody: e.target.value })} />
          ) : (
            <Textarea label="About text" rows={6} maxLength={2000} value={v.aboutBody} error={fields.aboutBody} disabled={!canUpdate} onChange={(e) => patch({ aboutBody: e.target.value })} help="Shown in the About Us card on the app's home page." />
          )}
        </div>
      </Card>

      <Card
        title="Image slider"
        action={canUpdate && v.slides.length < 8 && <Button size="sm" icon={<Plus className="size-4" />} onClick={() => patch({ slides: [...v.slides, { title: "", body: "", titleKn: "", bodyKn: "", image: [] }] })}>Add slide</Button>}
      >
        {v.slides.length === 0 ? (
          <p className="text-sm text-muted">No slides yet, so the app shows no slider. Add slides and save; they appear in the app at once.</p>
        ) : (
          <ul className="flex flex-col gap-5">
            {v.slides.map((s, i) => (
              <li key={i} className="grid gap-4 rounded-xl border border-line p-4 md:grid-cols-[auto_1fr_auto]">
                <ImagePicker label={`Slide ${i + 1} image`} value={s.image} onChange={(image) => setSlide(i, { image })} disabled={!canUpdate} />
                <div className="flex flex-col gap-3">
                  {kn ? (
                    <>
                      <Input label="Title in Kannada" lang="kn" maxLength={120} value={s.titleKn} error={fields[`slides.${i}.titleKn`]} disabled={!canUpdate} onChange={(e) => setSlide(i, { titleKn: e.target.value })} />
                      <Textarea label="Caption in Kannada" lang="kn" rows={2} maxLength={300} value={s.bodyKn} error={fields[`slides.${i}.bodyKn`]} disabled={!canUpdate} onChange={(e) => setSlide(i, { bodyKn: e.target.value })} />
                    </>
                  ) : (
                    <>
                      <Input label="Title" maxLength={120} value={s.title} error={fields[`slides.${i}.title`]} disabled={!canUpdate} onChange={(e) => setSlide(i, { title: e.target.value })} />
                      <Textarea label="Caption" rows={2} maxLength={300} value={s.body} error={fields[`slides.${i}.body`]} disabled={!canUpdate} onChange={(e) => setSlide(i, { body: e.target.value })} />
                    </>
                  )}
                </div>
                {canUpdate && <IconButton label={`Remove slide ${i + 1}`} onClick={() => patch({ slides: v.slides.filter((_, j) => j !== i) })}><Trash2 className="size-4" /></IconButton>}
              </li>
            ))}
          </ul>
        )}
      </Card>

      <div className="grid gap-5 lg:grid-cols-2">
        <Card title="Our Vision">
          <div className="flex flex-col gap-4">
            {kn ? (
              <>
                <Input label="Heading in Kannada" lang="kn" maxLength={120} placeholder="ನಮ್ಮ ದೃಷ್ಟಿ" value={v.kn.visionTitle} error={fields["kn.visionTitle"]} disabled={!canUpdate} onChange={(e) => setKn({ visionTitle: e.target.value })} />
                <Textarea label="Text in Kannada" lang="kn" rows={5} maxLength={2000} value={v.kn.visionBody} error={fields["kn.visionBody"]} disabled={!canUpdate} onChange={(e) => setKn({ visionBody: e.target.value })} />
              </>
            ) : (
              <>
                <Input label="Heading" maxLength={120} placeholder="Our Vision" value={v.visionTitle} error={fields.visionTitle} disabled={!canUpdate} onChange={(e) => patch({ visionTitle: e.target.value })} />
                <Textarea label="Text" rows={5} maxLength={2000} value={v.visionBody} error={fields.visionBody} disabled={!canUpdate} onChange={(e) => patch({ visionBody: e.target.value })} />
              </>
            )}
            <ImagePicker label="Image" value={v.visionImage} onChange={(visionImage) => patch({ visionImage })} disabled={!canUpdate} />
          </div>
        </Card>
        <Card title="Our Mission">
          <div className="flex flex-col gap-4">
            {kn ? (
              <>
                <Input label="Heading in Kannada" lang="kn" maxLength={120} placeholder="ನಮ್ಮ ಧ್ಯೇಯ" value={v.kn.missionTitle} error={fields["kn.missionTitle"]} disabled={!canUpdate} onChange={(e) => setKn({ missionTitle: e.target.value })} />
                <Textarea label="Text in Kannada" lang="kn" rows={5} maxLength={2000} value={v.kn.missionBody} error={fields["kn.missionBody"]} disabled={!canUpdate} onChange={(e) => setKn({ missionBody: e.target.value })} />
              </>
            ) : (
              <>
                <Input label="Heading" maxLength={120} placeholder="Our Mission" value={v.missionTitle} error={fields.missionTitle} disabled={!canUpdate} onChange={(e) => patch({ missionTitle: e.target.value })} />
                <Textarea label="Text" rows={5} maxLength={2000} value={v.missionBody} error={fields.missionBody} disabled={!canUpdate} onChange={(e) => patch({ missionBody: e.target.value })} />
              </>
            )}
            <ImagePicker label="Image" value={v.missionImage} onChange={(missionImage) => patch({ missionImage })} disabled={!canUpdate} />
          </div>
        </Card>
      </div>

      {canUpdate && (
        <div className="flex justify-end">
          <Button variant="primary" loading={busy} onClick={save}>Save home page</Button>
        </div>
      )}
    </div>
  );
}

/* ---------------- Profile pages ---------------- */

function Pages() {
  const { can } = useAuth();
  const toast = useToast();
  const { data, error, reload } = useApi<{ items: AppPage[] }>("/content/pages");
  const [edit, setEdit] = useState<AppPage | "new" | null>(null);
  const [del, setDel] = useState<AppPage | null>(null);

  if (error && !data) return <Card><ErrorState error={error} onRetry={reload} /></Card>;
  if (!data) return <Skeleton className="h-80 w-full" />;
  return (
    <>
      <Card
        title="Profile pages"
        action={can("settings.create") && <Button variant="primary" size="sm" icon={<Plus className="size-4" />} onClick={() => setEdit("new")}>New page or link</Button>}
        bodyClass="p-0"
      >
        <p className="border-b border-line px-5 py-3 text-sm text-muted">
          Published pages appear in this order under Profile in the app. A page shows its text; a link opens the web address instead. The sign-in screen links to the pages whose titles contain &ldquo;Terms&rdquo; and &ldquo;Privacy&rdquo;.
        </p>
        {data.items.length === 0 ? (
          <EmptyState icon={<FileText className="size-6" aria-hidden />} title="No pages yet" body="Add Terms & Conditions, Privacy Policy or any other page or link." />
        ) : (
          <ul className="divide-y divide-line">
            {data.items.map((p) => (
              <li key={p.id} className="flex items-start gap-4 px-5 py-4">
                <div className="flex size-11 shrink-0 items-center justify-center rounded-xl bg-bg text-muted">
                  {p.linkUrl ? <ExternalLink className="size-5" aria-hidden /> : <FileText className="size-5" aria-hidden />}
                </div>
                <div className="min-w-0 flex-1">
                  <div className="flex flex-wrap items-center gap-2">
                    <p className="font-semibold">{p.title}</p>
                    <StatusBadge tone={p.published ? "success" : "neutral"} label={p.published ? "Published" : "Draft"} />
                  </div>
                  <p className="mt-1 line-clamp-2 text-sm text-muted">
                    {p.linkUrl ? p.linkUrl : p.content.trim() ? p.content.replace(/[#*_>`]/g, "").slice(0, 200) : "No text yet."}
                  </p>
                  <p className="mt-1.5 text-xs text-muted">Position {p.sortOrder + 1} · Updated {date(p.updatedAt)}</p>
                </div>
                <div className="flex shrink-0 gap-1">
                  {can("settings.update") && <IconButton label={`Edit ${p.title}`} onClick={() => setEdit(p)}><Pencil className="size-4" /></IconButton>}
                  {can("settings.delete") && <IconButton label={`Delete ${p.title}`} onClick={() => setDel(p)}><Trash2 className="size-4" /></IconButton>}
                </div>
              </li>
            ))}
          </ul>
        )}
      </Card>
      {edit && <PageModal item={edit === "new" ? null : edit} nextOrder={data.items.length} onClose={() => setEdit(null)} onSaved={() => { setEdit(null); reload(); }} />}
      <ConfirmDialog open={!!del} onClose={() => setDel(null)} danger title="Delete this page?" body={del?.title} confirmLabel="Delete page"
        onConfirm={async () => { await api(`/content/pages/${del!.id}`, { method: "DELETE" }); toast("Page deleted"); reload(); }} />
    </>
  );
}

function PageModal({ item, nextOrder, onClose, onSaved }: { item: AppPage | null; nextOrder: number; onClose: () => void; onSaved: () => void }) {
  const toast = useToast();
  const [kind, setKind] = useState<"text" | "link">(item?.linkUrl ? "link" : "text");
  const [v, setV] = useState({ title: item?.title ?? "", content: item?.content ?? "", linkUrl: item?.linkUrl ?? "", position: String((item?.sortOrder ?? nextOrder) + 1), published: item?.published ?? true });
  const [kn, setKn] = useState({ title: knText(item?.kn, "title"), content: knText(item?.kn, "content") });
  const [lang, setLang] = useState<Lang>("en");
  const [fields, setFields] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState(false);
  const save = async () => {
    setBusy(true);
    setFields({});
    try {
      const pos = Math.max(1, Math.floor(Number(v.position) || 1));
      const body = {
        title: v.title, content: kind === "text" ? v.content : "", linkUrl: kind === "link" ? v.linkUrl : null, sortOrder: pos - 1, published: v.published,
        kn: { title: kn.title, content: kind === "text" ? kn.content : "" },
      };
      if (item) await api(`/content/pages/${item.id}`, { method: "PATCH", body });
      else await api("/content/pages", { body });
      toast(item ? "Page updated" : "Page added");
      onSaved();
    } catch (e) {
      if (e instanceof ApiError) { setFields(e.fields); if (knError(e.fields)) setLang("kn"); }
      toast(errMsg(e), "error");
    } finally {
      setBusy(false);
    }
  };
  return (
    <Modal open onClose={onClose} title={item ? "Edit page" : "New page or link"} width="max-w-2xl"
      footer={<><Button onClick={onClose}>Cancel</Button><Button variant="primary" loading={busy} onClick={save}>{item ? "Save changes" : "Add page"}</Button></>}>
      <div className="flex flex-col gap-4">
        <div className="grid gap-4 sm:grid-cols-[1fr_8rem]">
          <Input label="Title" required maxLength={120} value={v.title} error={fields.title ?? fields.slug} onChange={(e) => setV({ ...v, title: e.target.value })} help="Shown in the app's Profile menu, e.g. Terms & Conditions." />
          <Input label="Position" type="number" min={1} value={v.position} error={fields.sortOrder} onChange={(e) => setV({ ...v, position: e.target.value })} />
        </div>
        <Tabs label="Page type" value={kind} onChange={setKind} tabs={[{ value: "text", label: "Page with text" }, { value: "link", label: "Link to a website" }]} />
        <LangTabs value={lang} onChange={setLang} />
        {lang === "kn" ? (
          <>
            <Input label="Title in Kannada" lang="kn" maxLength={120} value={kn.title} error={fields["kn.title"]} onChange={(e) => setKn({ ...kn, title: e.target.value })} help={KN_HELP} />
            {kind === "text" && (
              <Textarea label="Text in Kannada" lang="kn" rows={14} maxLength={50000} value={kn.content} error={fields["kn.content"]} onChange={(e) => setKn({ ...kn, content: e.target.value })}
                help="Start a line with ## for a heading, - for a bullet. Wrap words in **double stars** for bold." />
            )}
          </>
        ) : kind === "text" ? (
          <Textarea label="Text" rows={14} maxLength={50000} value={v.content} error={fields.content} onChange={(e) => setV({ ...v, content: e.target.value })}
            help="Start a line with ## for a heading, - for a bullet. Wrap words in **double stars** for bold." />
        ) : (
          <Input label="Web address" required type="url" maxLength={500} placeholder="https://" value={v.linkUrl} error={fields.linkUrl ?? fields.content} onChange={(e) => setV({ ...v, linkUrl: e.target.value })} help="Opens in the phone's browser." />
        )}
        <label className="flex items-center gap-3 text-sm"><Switch label="Show in the app" checked={v.published} onChange={(published) => setV({ ...v, published })} /> Show in the app</label>
      </div>
    </Modal>
  );
}
