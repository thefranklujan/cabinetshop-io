"use client";
import { useEffect, useRef } from "react";
import { X } from "lucide-react";

/** 16px text on phones stops iOS from zooming into a field; 44px meets touch-target size. */
export const TOUCH_INPUT = "input text-[16px] sm:text-[13px] min-h-[44px]";

export function Field({ label, children }: { label: string; children: React.ReactNode }) {
  return (
    <label className="block">
      <span className="label">{label}</span>
      {children}
    </label>
  );
}

/** Bottom sheet on phones, centered dialog on larger screens. Escape closes; focus returns. */
export function Sheet({ title, onClose, children }: { title: string; onClose: () => void; children: React.ReactNode }) {
  const ref = useRef<HTMLDivElement>(null);
  // Callers pass inline closures; keep the latest one without re-running the effect, so
  // focus is restored only when the sheet actually closes (not on every keystroke).
  const close = useRef(onClose);
  close.current = onClose;
  useEffect(() => {
    const previous = document.activeElement as HTMLElement | null;
    const onKey = (e: KeyboardEvent) => { if (e.key === "Escape") close.current(); };
    document.addEventListener("keydown", onKey);
    return () => {
      document.removeEventListener("keydown", onKey);
      previous?.focus?.();
    };
  }, []);
  return (
    <div className="fixed inset-0 bg-black/70 z-50 flex items-end sm:items-center justify-center sm:p-4" onClick={onClose}>
      <div
        ref={ref}
        role="dialog"
        aria-modal="true"
        aria-label={title}
        className="card w-full sm:max-w-lg max-h-[92vh] overflow-y-auto p-5 sm:p-7 rounded-b-none sm:rounded-b-[14px]"
        onClick={(e) => e.stopPropagation()}
      >
        <div className="flex items-start justify-between gap-4 mb-5">
          <h2 className="text-xl font-bold">{title}</h2>
          <button onClick={onClose} aria-label="Close" className="text-neutral-500 hover:text-white min-w-[44px] min-h-[44px] -mr-3 -mt-3 grid place-items-center">
            <X className="w-5 h-5" />
          </button>
        </div>
        {children}
      </div>
    </div>
  );
}

export function LoadError({ message, onRetry }: { message: string; onRetry: () => void }) {
  return (
    <div role="alert" className="card p-8 text-center border-red-500/30">
      <p className="text-white font-semibold mb-1">Couldn’t load your shop’s records.</p>
      <p className="text-neutral-500 text-[13px] mb-5">Nothing was deleted. {message}</p>
      <button className="btn btn-primary min-h-[44px]" onClick={onRetry}>Try again</button>
    </div>
  );
}
