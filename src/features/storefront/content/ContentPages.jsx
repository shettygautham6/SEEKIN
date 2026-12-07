import { useState } from "react";
import { Link, useLocation, useParams } from "react-router-dom";
import { useMutation, useQuery } from "@tanstack/react-query";
import { Badge, Button, Card, EmptyState, ErrorState, Input, Select } from "../../../components/ui/Primitives.jsx";
import { formatInrFromPaise } from "../../../lib/money.js";
import { fetchHomePayload, fetchPublicOffers } from "../../../services/storefrontApi.js";
import { createStorefrontSupportTicket } from "../../../services/staffApi.js";
import { TICKET_CATEGORIES } from "../../../lib/staffHelpers.js";
import { useAuth } from "../../../app/AuthContext.jsx";

export function OffersPage() {
  const offersQuery = useQuery({
    queryKey: ["storefront-offers"],
    queryFn: fetchPublicOffers,
  });

  if (offersQuery.isLoading) return <div className="mx-auto max-w-4xl px-4 py-12"><p className="text-sm text-[var(--muted-text)]">Loading active offers...</p></div>;
  if (offersQuery.isError) return <div className="mx-auto max-w-2xl px-4 py-12"><ErrorState message={offersQuery.error.message} onRetry={offersQuery.refetch} /></div>;

  const offers = offersQuery.data || [];

  return (
    <div className="mx-auto max-w-[1440px] px-4 md:px-8 lg:px-12 py-10 space-y-6">
      <div>
        <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">Offers & Seasonal Drops</h1>
        <p className="text-sm text-[var(--muted-text)] mt-1">
          Public seasonal and flash promotions. Private coupon codes are validated securely at checkout without exposing code lists.
        </p>
      </div>

      {offers.length === 0 ? (
        <EmptyState title="No public flash or seasonal offers active right now" />
      ) : (
        <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-5">
          {offers.map((o) => (
            <Card key={o.id}>
              <Badge tone="accent">{o.promo_type}</Badge>
              <h2 className="mt-2 text-lg font-bold">{o.name}</h2>
              <p className="mt-1 text-sm font-semibold text-[var(--strong-accent)]">
                {o.discount_type === "percentage"
                  ? `${(o.discount_value / 100).toFixed(0)}% OFF`
                  : `${formatInrFromPaise(o.discount_value)} OFF`}
              </p>
              <p className="mt-2 text-xs text-[var(--muted-text)]">
                Min order: {formatInrFromPaise(o.min_order_paise)}
                {o.ends_at ? ` • Ends ${new Date(o.ends_at).toLocaleDateString()}` : ""}
              </p>
              <Link to="/shop" className="mt-4 inline-block text-xs font-semibold underline">
                Browse Eligible Products
              </Link>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
}

export function PolicyPage({ sectionKey }) {
  const { key } = useParams();
  const targetKey = sectionKey || key;
  const homeQuery = useQuery({ queryKey: ["storefront-home"], queryFn: fetchHomePayload });

  if (homeQuery.isLoading) return <div className="mx-auto max-w-3xl px-4 py-12"><p className="text-sm text-[var(--muted-text)]">Loading policy...</p></div>;
  if (homeQuery.isError) return <div className="mx-auto max-w-2xl px-4 py-12"><ErrorState message={homeQuery.error.message} /></div>;

  const sections = homeQuery.data?.content_sections || [];
  const doc = sections.find((s) => s.section_key === targetKey);

  return (
    <div className="mx-auto max-w-3xl px-4 py-12 space-y-6">
      {!doc ? (
        <EmptyState title="This information is currently unavailable" description="Contact customer support if you need help with an order or store policy." />
      ) : (
        <Card>
          <Badge tone="neutral">Admin-Managed Policy</Badge>
          <h1 className="font-display text-4xl font-bold uppercase mt-2">{doc.title}</h1>
          <div className="mt-4 text-sm leading-relaxed text-[var(--muted-text)] whitespace-pre-line">
            {doc.body}
          </div>
        </Card>
      )}
    </div>
  );
}

export function HelpPage() {
  const { session, loading } = useAuth();
  const location = useLocation();
  const homeQuery = useQuery({ queryKey: ["storefront-home"], queryFn: fetchHomePayload });
  const sections = homeQuery.data?.content_sections || [];
  const [subject, setSubject] = useState(() => {
    const reference = location.state?.orderReference;
    return typeof reference === "string" && /^[a-z0-9-]{1,60}$/i.test(reference) ? `Help with order ${reference}` : "";
  });
  const [category, setCategory] = useState("general_enquiry");
  const [description, setDescription] = useState("");
  const [ticketRef, setTicketRef] = useState("");
  const [ticketErr, setTicketErr] = useState("");

  const ticketMut = useMutation({
    mutationFn: () => createStorefrontSupportTicket({ subject, category, description }),
    onSuccess: (res) => {
      setTicketErr("");
      setTicketRef(res?.ticket_ref || "Created");
      setSubject("");
      setDescription("");
    },
    onError: (e) => setTicketErr(e.message),
  });

  return (
    <div className="mx-auto max-w-4xl px-4 py-12 space-y-6">
      <div>
        <h1 className="font-display text-4xl md:text-5xl font-bold uppercase">Help Centre & Policies</h1>
        <p className="text-sm text-[var(--muted-text)] mt-1">
          Truthful policies, FAQ, and academic demonstration disclosures managed in Admin Content Settings.
        </p>
      </div>

      <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
        {sections.map((s) => (
          <Card key={s.section_key} title={s.title}>
            <p className="text-sm text-[var(--muted-text)]">{s.body}</p>
          </Card>
        ))}
      </div>

      <Card title="Need Help? Submit a Support Request">
        {loading ? <p role="status">Checking your session…</p> : !session ? (
          <p className="text-xs text-[var(--muted-text)]">
            Please <Link to="/login" className="font-semibold underline text-[var(--ink)]">sign in to your customer account</Link> to submit an enquiry to our support team.
          </p>
        ) : (
          <form
            onSubmit={(e) => {
              e.preventDefault();
              ticketMut.mutate();
            }}
            className="space-y-3"
          >
            {ticketErr ? <ErrorState message={ticketErr} /> : null}
            {ticketRef ? (
              <p className="rounded-lg border border-emerald-500/30 bg-emerald-500/10 p-3 text-xs text-[var(--success)]">
                Support ticket <strong>{ticketRef}</strong> submitted. Our team will respond shortly.
              </p>
            ) : null}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <Input id="hp-sub" label="Subject" required value={subject} onChange={(e) => setSubject(e.target.value)} placeholder="Order or product question" />
              <Select id="hp-cat" label="Category" value={category} onChange={(e) => setCategory(e.target.value)}>
                {TICKET_CATEGORIES.map((c) => <option key={c.value} value={c.value}>{c.label}</option>)}
              </Select>
            </div>
            <Input id="hp-desc" label="How can we help?" required value={description} onChange={(e) => setDescription(e.target.value)} placeholder="Include any relevant details" />
            <Button type="submit" disabled={ticketMut.isPending}>{ticketMut.isPending ? "Submitting..." : "Submit Support Request"}</Button>
          </form>
        )}
      </Card>
    </div>
  );
}
