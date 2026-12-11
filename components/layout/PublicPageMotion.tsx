"use client";

import { usePathname } from "next/navigation";
import { useEffect, useRef, type ReactNode } from "react";

export default function PublicPageMotion({ children }: { children: ReactNode }) {
  const pathname = usePathname();
  const content = useRef<HTMLDivElement>(null);
  const previousPath = useRef(pathname);

  useEffect(() => {
    if (previousPath.current === pathname) return;
    previousPath.current = pathname;

    const element = content.current;
    const preference = window.matchMedia("(prefers-reduced-motion: reduce)");
    if (!element?.animate || preference.matches) return;

    const animation = element.animate(
      [{ opacity: 0.88, translate: "0 5px" }, { opacity: 1, translate: "0 0" }],
      { duration: 190, easing: "cubic-bezier(.2,.75,.25,1)" },
    );
    const respectPreference = () => {
      if (preference.matches) animation.cancel();
    };
    preference.addEventListener("change", respectPreference);
    return () => {
      preference.removeEventListener("change", respectPreference);
      animation.cancel();
    };
  }, [pathname]);

  return <div ref={content} className="public-page-content flex-1">{children}</div>;
}
