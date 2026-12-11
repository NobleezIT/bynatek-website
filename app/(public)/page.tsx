
import FeaturedCourses from "@/components/home/FeaturedCourses";
import Hero from "@/components/home/Hero";
import AboutPreview from "@/components/home/AboutPreview";
import Services from "@/components/home/Services";

export default function Home() {
  return (
    <main>
      <Hero />
      <FeaturedCourses />
      <Services />
      <AboutPreview />
    </main>
  );
}
