import type { Charge, StudentDetail } from "./records";
import type { VersionedName } from "./shared";
export type Person = {
  studentId: number;
  studentName: string;
  studentNumber: string;
};
export type Address = { roomId: number; label: string };
export type Lists = {
  charges: Person & Charge;
  payments: Person &
    StudentDetail["payments"][number] & { paymentMode: string };
  placements: Person &
    Address & {
      id: number;
      stayId: number;
      startAt: string;
      endAt: string | null;
      active: boolean;
    };
  leaves: Person & StudentDetail["leaves"][number] & { openStay: boolean };
  gates: Person & StudentDetail["gates"][number];
  staff: VersionedName & { code: string; assignmentCount: number };
  duties: VersionedName;
  assignments: {
    id: number;
    staffId: number;
    staffName: string;
    dutyId: number;
    dutyName: string;
    blockId: number | null;
    blockName: string;
    startAt: string;
    endAt: string;
    version: string;
    editable: boolean;
    cancelledAt: string | null;
    cancelReason: string | null;
    previousId: number | null;
    shift:boolean;
    scheduleType:string;
  };
};
export type ReportRecord = Record<string, string | number | null>;
export type Cell = string | number | boolean | null | undefined;
export function cell(row: object, key: string): Cell {
  const value: unknown = Object.hasOwn(row, key)
    ? Reflect.get(row, key)
    : undefined;
  if (
    typeof value === "string" ||
    typeof value === "number" ||
    typeof value === "boolean" ||
    value == null
  )
    return value;
  throw Error("Geçersiz tablo değeri.");
}
