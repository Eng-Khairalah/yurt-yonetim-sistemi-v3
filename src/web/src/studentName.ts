export function validStudentName(value: string) {
  return value.trim().length <= 60 && /\p{L}/u.test(value) &&
    !/[^\p{L}\p{M} '’‐‑-]/u.test(value) && !/(?:^|[ '’‐‑-])\p{M}/u.test(value);
}
