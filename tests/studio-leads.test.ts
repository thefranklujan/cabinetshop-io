import { describe, it, expect, vi, beforeEach, afterEach } from "vitest";

// Public leads are saved in Supabase first and then also sent to Studio when
// STUDIO_INTAKE_KEY is set. Studio failing must never fail the visitor.

const rpc = vi.fn();
vi.mock("@/lib/supabase/server", () => ({
  createClient: () => ({ rpc }),
}));

const { POST: earlyAccess } = await import("@/app/api/early-access/route");
const { POST: contact } = await import("@/app/api/contact/route");

const req = (body: unknown) =>
  new Request("http://localhost/api/test", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body),
  }) as never;

const fetchMock = vi.fn();

beforeEach(() => {
  rpc.mockReset();
  rpc.mockResolvedValue({ error: null });
  fetchMock.mockReset();
  vi.stubGlobal("fetch", fetchMock);
  vi.spyOn(console, "error").mockImplementation(() => {});
});

afterEach(() => {
  vi.unstubAllGlobals();
  vi.unstubAllEnvs();
  vi.restoreAllMocks();
});

const sentBody = () => JSON.parse(fetchMock.mock.calls[0][1].body as string);

describe("Studio lead forwarding", () => {
  it("sends nothing when STUDIO_INTAKE_KEY is unset", async () => {
    vi.stubEnv("STUDIO_INTAKE_KEY", "");
    const res = await contact(req({ email: "a@b.co", message: "hi" }));
    expect(res.status).toBe(200);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("sends a contact lead to Studio after the Supabase save", async () => {
    vi.stubEnv("STUDIO_INTAKE_KEY", "test-key");
    fetchMock.mockResolvedValue(new Response(JSON.stringify({ leadId: "L1" }), { status: 201 }));
    const res = await contact(req({ name: "Jo", shopName: "Acme", email: "a@b.co", message: "hi there" }));
    expect(res.status).toBe(200);
    expect(rpc).toHaveBeenCalledWith("submit_contact", expect.anything());
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe("https://studio.craftedsystems.io/api/intake/v1/leads");
    expect(init.headers.Authorization).toBe("Bearer test-key");
    expect(init.headers["Idempotency-Key"]).toMatch(/^[0-9a-f-]{36}$/);
    expect(sentBody()).toEqual({
      name: "Jo",
      email: "a@b.co",
      company: "Acme",
      message: "hi there",
      source: "cabinetshop.io/contact",
    });
  });

  it("sends early-access details under the message, named by shop when no owner", async () => {
    vi.stubEnv("STUDIO_INTAKE_KEY", "test-key");
    fetchMock.mockResolvedValue(new Response(JSON.stringify({ leadId: "L2" }), { status: 201 }));
    const res = await earlyAccess(req({ shopName: "Acme", email: "a@b.co", phone: "555-1212", city: "Austin" }));
    expect(res.status).toBe(200);
    const body = sentBody();
    expect(body.name).toBe("Acme");
    expect(body.company).toBe("Acme");
    expect(body.source).toBe("cabinetshop.io/early-access");
    expect(body.message).toBe("Early access request\n\n---\nPhone: 555-1212\nCity: Austin");
  });

  it("does not send to Studio when the Supabase save fails", async () => {
    vi.stubEnv("STUDIO_INTAKE_KEY", "test-key");
    rpc.mockResolvedValue({ error: { message: "permission denied" } });
    const res = await contact(req({ email: "a@b.co", message: "hi" }));
    expect(res.status).toBe(502);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it("still succeeds when Studio answers with an error", async () => {
    vi.stubEnv("STUDIO_INTAKE_KEY", "test-key");
    fetchMock.mockResolvedValue(new Response(JSON.stringify({ error: "bad" }), { status: 500 }));
    const res = await earlyAccess(req({ shopName: "Acme", email: "a@b.co" }));
    expect(res.status).toBe(200);
    expect(await res.json()).toEqual({ success: true });
    const logged = vi.mocked(console.error).mock.calls.flat().join(" ");
    expect(logged).toContain("status 500");
    expect(logged).not.toContain("a@b.co");
  });

  it("still succeeds when the Studio request throws", async () => {
    vi.stubEnv("STUDIO_INTAKE_KEY", "test-key");
    fetchMock.mockRejectedValue(new Error("network down"));
    const res = await contact(req({ email: "a@b.co", message: "secret words" }));
    expect(res.status).toBe(200);
    const logged = vi.mocked(console.error).mock.calls.flat().join(" ");
    expect(logged).not.toContain("a@b.co");
    expect(logged).not.toContain("secret words");
  });
});
