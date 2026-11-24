
import Link from "next/link";
import {
  ArrowRight,
  Target,
  Lightbulb,
  Handshake,
} from "lucide-react";

const values = [
  {
    title: "Practical Learning",
    icon: Target,
  },
  {
    title: "Innovative Solutions",
    icon: Lightbulb,
  },
  {
    title: "Professional Support",
    icon: Handshake,
  },
];

export default function AboutPreview() {
  return (
    <section className="bg-white py-20">

      <div className="mx-auto grid max-w-7xl items-center gap-12 px-6 lg:grid-cols-2 lg:px-8">

        <div>
          <span className="text-sm font-bold uppercase tracking-widest text-secondary">
            Who We Are
          </span>

          <h2 className="mt-4 text-3xl font-bold leading-tight text-primary sm:text-4xl">
            Your Partner in Technology,
            Learning and Digital Growth
          </h2>

          <p className="mt-6 leading-relaxed text-muted">
            Bynatek Digital Limited is a Nigerian technology
            and digital solutions company committed to making
            technology education, professional expertise and
            practical digital solutions more accessible.
          </p>

          <p className="mt-4 leading-relaxed text-muted">
            Whether you are developing new skills, improving
            business operations or seeking reliable technical
            support, Bynatek brings together the knowledge
            and solutions needed to move forward.
          </p>

          <Link
            href="/about"
            className="mt-7 inline-flex items-center gap-2 font-semibold text-primary hover:text-secondary"
          >
            Learn More About Us
            <ArrowRight size={18} />
          </Link>
        </div>

        <div className="rounded-2xl bg-background p-6 sm:p-8">

          <h3 className="mb-6 text-xl font-bold text-primary">
            What Drives Us
          </h3>

          <div className="space-y-4">
            {values.map((item) => {
              const Icon = item.icon;

              return (
                <div
                  key={item.title}
                  className="flex items-center gap-4 rounded-xl border border-border bg-white p-5"
                >
                  <div className="rounded-lg bg-primary/10 p-3">
                    <Icon
                      size={26}
                      className="text-primary"
                    />
                  </div>

                  <span className="font-semibold text-primary">
                    {item.title}
                  </span>
                </div>
              );
            })}
          </div>

        </div>

      </div>
    </section>
  );
}
