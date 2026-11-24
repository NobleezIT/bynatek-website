
import Link from "next/link";
import {
  GraduationCap,
  ChartNoAxesCombined,
  Monitor,
  ArrowRight,
  CheckCircle2,
} from "lucide-react";

const services = [
  {
    title: "Bynatek Academy",
    description:
      "Develop practical and in-demand technology skills through structured training programmes.",
    icon: GraduationCap,
    features: [
      "Data Analysis and Business Intelligence",
      "Python and Data Science",
      "Artificial Intelligence",
      "Digital Skills Training",
    ],
    href: "/academy",
    button: "Explore Academy",
  },
  {
    title: "Professional Services",
    description:
      "Make informed decisions and improve business operations with professional data and business solutions.",
    icon: ChartNoAxesCombined,
    features: [
      "Data Analysis and Visualisation",
      "Research Data Support",
      "Business Registration Assistance",
      "Business and Digital Consultancy",
    ],
    href: "/services",
    button: "Explore Services",
  },
  {
    title: "IT Solutions",
    description:
      "Access practical technology solutions and reliable technical support for individuals and businesses.",
    icon: Monitor,
    features: [
      "Computer and Software Support",
      "Networking and Connectivity",
      "Website and Digital Solutions",
      "IT Consultancy",
    ],
    href: "/it-solutions",
    button: "Explore IT Solutions",
  },
];

export default function Services() {
  return (
    <section
      id="services"
      className="scroll-mt-40 bg-background py-20"
    >

      <div className="mx-auto max-w-7xl px-6 lg:px-8">

        {/* Section heading */}
        <div className="mx-auto mb-12 max-w-3xl text-center">

          <span className="text-sm font-bold uppercase tracking-widest text-secondary">
            What We Do
          </span>

          <h2 className="mt-4 text-3xl font-bold text-primary sm:text-4xl">
            Practical Solutions for a Digital World
          </h2>

          <p className="mt-4 leading-relaxed text-muted">
            Our services are designed to help individuals,
            businesses and organisations learn, grow and
            succeed through technology.
          </p>

        </div>

        {/* Service cards */}
        <div className="grid gap-6 md:grid-cols-2 lg:grid-cols-3">

          {services.map((service) => {
            const Icon = service.icon;

            return (
              <article
                key={service.title}
                className="flex flex-col rounded-2xl border border-border bg-white p-7 shadow-sm transition-all duration-300 hover:-translate-y-1 hover:shadow-lg"
              >

                <div className="mb-6 inline-flex w-fit rounded-xl bg-primary/10 p-4">
                  <Icon
                    size={34}
                    className="text-primary"
                  />
                </div>

                <h3 className="text-xl font-bold text-primary">
                  {service.title}
                </h3>

                <p className="mt-4 text-sm leading-relaxed text-muted">
                  {service.description}
                </p>

                <ul className="my-7 flex-1 space-y-3">
                  {service.features.map((feature) => (
                    <li
                      key={feature}
                      className="flex items-start gap-3 text-sm text-foreground"
                    >
                      <CheckCircle2
                        size={18}
                        className="mt-0.5 shrink-0 text-secondary"
                      />
                      {feature}
                    </li>
                  ))}
                </ul>

                <Link
                  href={service.href}
                  className="inline-flex items-center justify-between rounded-lg bg-primary px-5 py-3 text-sm font-semibold text-white transition-colors hover:bg-navy"
                >
                  {service.button}
                  <ArrowRight size={17} />
                </Link>

              </article>
            );
          })}

        </div>
      </div>
    </section>
  );
}
