export type Location = { roomId: number | null; label: string | null };
export type Student = Location & {
  archivedAt: string | null;
  id: number;
  number: string;
  firstName: string;
  lastName: string;
  name: string;
  birthDate: string;
  phone: string | null;
  version: string;
  stayId: number | null;
  placementId: number | null;
  bedId: number | null;
  blockId: number | null;
  balance: number;
  stayBalance: number;
};
export type Room = {
  id: number;
  number: string;
  blockId: number;
  blockCode: string;
  label: string;
  enabled: boolean;
  version: string;
  capacity: number;
  maintenance: number;
  operationalCapacity: number;
  occupied: number;
  available: number;
};
export type BedChoice = {
  bedId: number;
  blockId: number;
  blockCode: string;
  roomId: number;
  roomNumber: string;
  bedCode: string;
  label: string;
  state: string;
};
export type Bed = BedChoice & {
  id: number;
  code: string;
  enabled: boolean;
  bedEnabled: boolean;
  version: string;
  studentId: number | null;
  studentNumber: string | null;
  studentName: string | null;
};
export type RoomDetailRecord = Room & { slots: Bed[] };
type Interval = { id: number; startAt: string; endAt: string | null };
export type Charge = {
  id: number;
  chargeId: number;
  feeTypeName: string;
  period: string;
  dueDate: string;
  amount: number;
  paid: number;
  balance: number;
  overdue: boolean;
};
export type StudentDetail = {
  asOf: string;
  student: Student;
  stays: (Interval & { balance: number })[];
  placements: (Interval & Location)[];
  charges: Charge[];
  payments: {
    chargeId: number;
    id: number;
    paidAt: string;
    amount: number;
    reversalId: number | null;
    reversedAt: string | null;
    reason: string | null;
  }[];
  gates: { id: number; stayId: number; eventAt: string; direction: string }[];
  leaves: {
    expired: boolean;
    rejectionReason: string | null;
    id: number;
    stayId: number;
    version: string;
    status: string;
    reason: string;
    startAt: string;
    endAt: string;
  }[];
};
export type SearchPage<T> = {
  items: T[];
  total: number;
  page: number;
  pageSize: number;
};
