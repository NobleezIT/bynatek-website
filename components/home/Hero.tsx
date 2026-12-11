import Image from "next/image";
import Link from "next/link";
import { ArrowUpRight } from "lucide-react";

export default function Hero() {
  return (
    <section className="bg-white">
      <div className="content-shell grid items-center gap-8 py-10 sm:py-14 lg:grid-cols-[1.04fr_1fr] lg:gap-14 lg:py-16">
        <div>
          <p className="mb-4 font-semibold text-primary">Bynatek Academy</p>
          <h1 className="display-heading max-w-[12ch]">
            Build skills you can put to work.
          </h1>
          <p className="mt-5 max-w-[42ch] text-lg leading-relaxed text-foreground">
            Build practical skills in technology, from everyday digital tools to
            programming, data and AI. Explore the Academy and see which courses are open for applications.
          </p>
          <div className="mt-7 flex flex-wrap gap-3">
            <Link href="#courses" className="brand-action brand-action-primary">
              Explore courses <ArrowUpRight aria-hidden="true" size={18} />
            </Link>
            <Link href="/find-an-expert" className="brand-action brand-action-secondary">
              Find an Expert
            </Link>
          </div>
        </div>
        <div className="hero-image-enter relative aspect-[4/3] overflow-hidden rounded-tl-[3rem] rounded-tr-2xl rounded-b-2xl bg-sky-50 shadow-md sm:rounded-tl-[5rem]">
          <Image
            src="/images/academy-workshop.webp"
            alt="An instructor working with adult learners in a computer classroom"
            fill
            preload
            sizes="(min-width: 1280px) 552px, (min-width: 1024px) 46vw, 100vw"
            className="object-cover"
          />
        </div>
      </div>
    </section>
  );
}
