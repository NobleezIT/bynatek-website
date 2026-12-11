
import Navbar from "@/components/layout/Navbar";
import Footer from "@/components/layout/Footer";
import PublicPageMotion from "@/components/layout/PublicPageMotion";

export default function PublicLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <div className="flex min-h-screen flex-col">
      <Navbar />

      <PublicPageMotion>{children}</PublicPageMotion>

      <Footer />
    </div>
  );
}
