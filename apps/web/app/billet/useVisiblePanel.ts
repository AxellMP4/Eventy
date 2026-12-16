"use client";

import { useEffect, useRef } from "react";

// Laisser la première lecture et les actions manuelles indépendantes du défilement.
// Garder le minuteur existant afin qu'un aller-retour rapide ne multiplie pas les requêtes.
export function useVisiblePanel() {
  const panel = useRef<HTMLDivElement>(null);
  const visible = useRef(true);
  useEffect(() => {
    const element = panel.current;
    if (!element || !window.IntersectionObserver) return;
    const observer = new IntersectionObserver(
      (entries) => {
        visible.current = entries[entries.length - 1].isIntersecting;
      },
      { rootMargin: "80px 0px" },
    );
    observer.observe(element);
    return () => observer.disconnect();
  }, []);
  return { panel, visible };
}
