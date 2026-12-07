import "./globals.css";
import type { Metadata } from "next";
import { Barlow_Semi_Condensed, Instrument_Sans, IBM_Plex_Mono } from "next/font/google";

const barlow = Barlow_Semi_Condensed({
  subsets: ["latin"],
  weight: ["600", "700", "800"],
  display: "swap",
  variable: "--font-barlow",
});
const instrument = Instrument_Sans({
  subsets: ["latin"],
  display: "swap",
  variable: "--font-instrument",
});
const plexMono = IBM_Plex_Mono({
  subsets: ["latin"],
  weight: ["500", "600"],
  display: "swap",
  variable: "--font-plex-mono",
});

export const metadata: Metadata = {
  title: "CabinetShop.io — Operating System for Custom Cabinet Shops",
  icons: { icon: { url: "/cabinetshop-mark.svg", type: "image/svg+xml" } },
  description: "Run your entire cabinet shop from one live board.",
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${barlow.variable} ${instrument.variable} ${plexMono.variable}`}>
      <body>{children}</body>
    </html>
  );
}
