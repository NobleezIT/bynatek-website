
import Link from "next/link";
import {
  ArrowRight,
  GraduationCap,
  ChartNoAxesCombined,
  Monitor,
  UsersRound,
} from "lucide-react";

const highlights = [
  {
    title: "Technology Education",
    description: "Practical digital skills",
    icon: GraduationCap,
  },
  {
    title: "Professional Services",
    description: "Data and business support",
    icon: ChartNoAxesCombined,
  },
  {
    title: "IT Solutions",
    description: "Reliable technology support",
    icon: Monitor,
  },
  {
    title: "Expert Connections",
    description: "Instructors and tutors",
    icon: UsersRound,
  },
];

export default function Hero() {
  return (
    <section className="relative overflow-hidden bg-primary text-white">

      {/* Decorative background */}
      <div
        aria-hidden="true"
        className="pointer-events-none absolute -right-40 -top-40 h-96 w-96 rounded-full bg-secondary/20 blur-3xl"
      />

      <div
        aria-hidden="true"
        className="pointer-events-none absolute -bottom-40 left-0 h-80 w-80 rounded-full bg-accent/10 blur-3xl"
      />

      <div className="relative mx-auto grid max-w-7xl items-center gap-12 px-6 py-20 lg:grid-cols-2 lg:px-8 lg:py-28">

        {/* Hero text */}
        <div>
          <span className="inline-flex rounded-full border border-white/20 bg-white/10 px-4 py-2 text-xs font-semibold tracking-wider text-sky-200">
            TECHNOLOGY. LEARNING. SOLUTIONS.
          </span>

          <h1 className="mt-7 text-4xl font-bold leading-tight tracking-tight sm:text-5xl lg:text-6xl">
            Empowering People.
            <span className="mt-2 block text-sky-300">
              Transforming Businesses.
            </span>
          </h1>

          <p className="mt-6 max-w-xl text-base leading-relaxed text-slate-200 sm:text-lg">
            Bynatek Digital Limited provides technology education,
            professional services and practical digital solutions
            to help individuals, businesses and organisations thrive
            in an evolving digital world.
          </p>

          <div className="mt-9 flex flex-wrap gap-4">

            <Link
              href="#services"
              className="inline-flex items-center gap-2 rounded-lg bg-white px-6 py-4 text-sm font-semibold text-primary transition-colors hover:bg-slate-100"
            >
              Explore Our Services
              <ArrowRight size={18} />
            </Link>

            <Link
              href="/find-an-expert"
              className="inline-flex items-center justify-center rounded-lg border border-white/40 px-6 py-4 text-sm font-semibold text-white transition-colors hover:bg-white/10"
            >
              Find an Expert
            </Link>

          </div>
        </div>

        {/* Service highlights */}
        <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">

          {highlights.map((item) => {
            const Icon = item.icon;

            return (
              <div
                key={item.title}
                className="rounded-2xl border border-white/15 bg-white/10 p-6 backdrop-blur-sm transition-colors hover:bg-white/15"
              >
                <div className="mb-5 inline-flex rounded-xl bg-white/10 p-3">
                  <Icon
                    size={30}
                    className="text-sky-300"
                  />
                </div>

                <h2 className="text-lg font-semibold">
                  {item.title}
                </h2>

                <p className="mt-2 text-sm leading-relaxed text-slate-300">
                  {item.description}
                </p>
              </div>
            );
          })}

        </div>

      </div>
    </section>
  );
}
