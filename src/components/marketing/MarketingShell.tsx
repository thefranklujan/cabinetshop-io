import Link from "next/link";
import Brand from "@/components/Brand";

const NAV = [
  { href: "/", label: "Home" },
  { href: "/features", label: "Features" },
  { href: "/pricing", label: "Pricing" },
  { href: "/about", label: "About" },
  { href: "/contact", label: "Contact" },
];

export default function MarketingShell({ children }: { children: React.ReactNode }) {
  return (
    <div className="min-h-screen bg-paper text-ink">
      <header className="sticky top-0 z-40 bg-surface border-b border-line">
        <div className="max-w-[1240px] mx-auto px-2 min-[375px]:px-4 sm:px-7 py-4 flex items-center justify-between gap-2">
          <Link href="/" className="flex items-center">
            <Brand />
          </Link>
          <nav className="hidden md:flex gap-4 lg:gap-8 text-[14px] text-body">
            {NAV.slice(1).map((n) => (
              <Link key={n.href} href={n.href} className="hover:text-ink transition">
                {n.label}
              </Link>
            ))}
          </nav>
          <div className="flex items-center gap-1 sm:gap-2">
            <Link href="/sign-in" className="hidden min-[375px]:inline-flex items-center whitespace-nowrap min-h-[44px] text-[13px] font-semibold text-body hover:text-ink px-1 sm:px-3 py-2">
              Sign in
            </Link>
            <Link
              href="/sign-up"
              className="inline-flex items-center gap-2 whitespace-nowrap bg-amber-500 hover:bg-amber-400 text-ink font-bold text-[13px] px-3 sm:px-4 py-2.5 rounded-lg transition"
            >
              Start free<span className="hidden sm:inline"> →</span>
            </Link>
          </div>
        </div>
      </header>

      <main>{children}</main>

      <footer className="border-t border-line mt-32 py-14 text-[13px] text-muted">
        <div className="max-w-[1240px] mx-auto px-7 grid md:grid-cols-4 gap-10">
          <div className="md:col-span-2">
            <Link href="/" className="flex items-center">
              <Brand />
            </Link>
            <p className="mt-4 max-w-sm text-muted">
              Follow-ups and job tracking for custom cabinet shops. A Crafted Systems product.
            </p>
          </div>
          <div>
            <div className="text-[11px] uppercase tracking-widest text-muted font-bold mb-3">Product</div>
            <ul className="space-y-2">
              <li><Link href="/features" className="hover:text-ink">Features</Link></li>
              <li><Link href="/pricing" className="hover:text-ink">Pricing</Link></li>
              <li><Link href="/sign-up" className="hover:text-ink">Start free</Link></li>
            </ul>
          </div>
          <div>
            <div className="text-[11px] uppercase tracking-widest text-muted font-bold mb-3">Company</div>
            <ul className="space-y-2">
              <li><Link href="/about" className="hover:text-ink">About</Link></li>
              <li><Link href="/contact" className="hover:text-ink">Contact</Link></li>
              <li><Link href="/support" className="hover:text-ink">Support</Link></li>
              <li><Link href="/privacy" className="hover:text-ink">Privacy</Link></li>
              <li><Link href="/terms" className="hover:text-ink">Terms</Link></li>
            </ul>
          </div>
        </div>
        <div className="max-w-[1240px] mx-auto px-7 mt-10 pt-6 border-t border-line text-[12px] text-muted flex flex-wrap justify-between gap-2">
          <div>© 2026 Crafted &amp; Company. All rights reserved.</div>
          <div>Built in Houston, TX</div>
        </div>
      </footer>
    </div>
  );
}
