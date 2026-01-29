import { browser } from "k6/browser";
import { expect } from "https://jslib.k6.io/k6-testing/0.5.0/index.js";
import { sleep } from 'k6';

export const options = {
  scenarios: {
    ui: {
      executor: "shared-iterations",
      options: {
        browser: {
          type: "chromium",
        },
      },
    },
  },
};

export default async function () {
  const page = await browser.newPage();

  try {
    await page.goto("https://entradas.pulpocon.es");
    console.log("Navigated to site");

    await page.locator('a.btn-primary').first().click()
    console.log("Clicked buy button");

    for (const [id, value] of Object.entries({
      ticket_name: "Nadia",
      ticket_surname: "Santalla",
      ticket_email: "nadia@nadia.moe",
      ticket_emailInvoice: "billing@devnullmail.com",
    })) {
      await page.locator(`#${id}`).type(value);
      console.log(`Filled ${id}`);
    }

    await page.locator("#ticket_shirtSize").selectOption('1');
    await page.locator("#ticket_feeding").selectOption('Omnivoro');
    await page.locator("#ticket_ticketConditions").check();
    console.log(`Filled selects and checkboxes`);

    sleep(5);

    await page.locator("#ticket_save").click();
    console.log(`Navigated to payment page`);

    sleep(5);

  } finally {
    await page.close();
  }
}
