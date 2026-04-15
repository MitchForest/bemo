import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Bemo",
  description: "Multi-sensory, AI-powered study app",
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
