import Image from "next/image";

export default function Brand() {
  return (
    <span className="inline-flex items-center gap-2 whitespace-nowrap font-display leading-none text-ink">
      <Image src="/cabinetshop-mark.svg" alt="" width={36} height={36} unoptimized />
      <span className="text-[26px] font-bold tracking-tight">
        CabinetShop<span className="text-[0.78em] font-semibold text-accent-deep">.io</span>
      </span>
    </span>
  );
}
