
import type { Metadata } from "next";
import { Suspense } from "react";
import { LoaderCircle } from "lucide-react";

export const metadata: Metadata = {
  title: {
    default: "Administration",
    template: "%s | Bynatek Administration",
  },
  robots: {
    index: false,
    follow: false,
  },
};

export default function AdminLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <div className="min-h-screen bg-slate-100">
      <Suspense
        fallback={
          <div className="flex min-h-screen flex-col items-center justify-center gap-4">
            <LoaderCircle className="h-10 w-10 animate-spin text-primary" />

            <p className="text-sm font-medium text-slate-600">
              Loading administration portal...
            </p>
          </div>
        }
      >
        {children}
      </Suspense>
    </div>
  );
}
