import { expect, test } from "vitest";
import { validStudentName } from "../src/studentName";

test.each(["Çağrı", "عَبْد الله", "O’Connor", "D'Arcy", "Jean-Luc", "李", "𐐀", "A\u0301", "कुमार"])("Uluslararası ad %s", name => {
  expect(validStudentName(name)).toBe(true);
});
test.each(["","  ","---","A0","A١","A۹","A\n","\tB","A@","B😀","\u0301A","A\u0000B","A".repeat(61)])("Geçersiz ad %j", name => {
  expect(validStudentName(name)).toBe(false);
});
