import http from "k6/http";
import { expect } from "https://jslib.k6.io/k6-testing/0.5.0/index.js";

export default function () {
  const res = http.get('https://pulpocon.es');
  expect(res.status).toBe(200);

  const doc = res.html();
  const header = doc.find('h2.claim > span').text();
  // expect(header).toBe("We've known each other, for so long");
  expect(header).toBe("The #GastroTech event in Galicia");
}
