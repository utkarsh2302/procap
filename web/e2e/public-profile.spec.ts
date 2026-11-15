import { expect, test } from "@playwright/test";
import { admin, makePerson, openPage, supabaseUrl } from "./test-people";


test("a public profile shows what the person chose, with Get your own carrying their invite code", async ({ page }) => {
  const asha = await makePerson("Asha Sharma", { company_name: "Shree Homes", skills: ["Plots", "Resale"] }, { shownOnWeb: true });
  // A profile photo in her own folder (a 1×1 PNG).
  const photoPath = `${asha.id}/photo.png`;
  const png = Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=", "base64");
  await fetch(`${supabaseUrl}/storage/v1/object/avatars/${photoPath}`, { method: "POST", headers: { ...admin, "Content-Type": "image/png" }, body: png });
  await fetch(`${supabaseUrl}/rest/v1/profiles?id=eq.${asha.id}`, {
    method: "PATCH",
    headers: admin,
    body: JSON.stringify({ avatar_path: photoPath }),
  });

  const problems = await openPage(page, `/u/${asha.shareCode}`);

  await expect(page.getByRole("heading", { level: 1, name: "Asha Sharma" })).toBeVisible();
  await expect(page.getByText("Jaipur · Shree Homes")).toBeVisible();
  await expect(page.getByText("Resale")).toBeVisible();
  await expect(page.getByText("RERA verified")).toHaveCount(0);
  await expect(page.locator(`img[src*="/storage/v1/object/sign/avatars/${asha.id}/photo.png"]`)).toHaveCount(1);
  const getYourOwn = page.getByRole("link", { name: "Get your own on ProCap" });
  await expect(getYourOwn).toHaveAttribute("href", new RegExp(`referrer=ref%3D${asha.shareCode}$`));
  expect(problems).toEqual([]);
});

test("a profile not shown on the web, and a made-up link, look the same and show nothing about anyone", async ({ page }) => {
  const ravi = await makePerson("Ravi Meena", { company_name: "Hidden Homes" });

  for (const code of [ravi.shareCode, "zzzz2222", "not-a-code"]) {
    const problems = await openPage(page, `/u/${code}`);
    await expect(page.getByRole("heading", { level: 1, name: "This profile is not public" })).toBeVisible();
    await expect(page.getByText("Ravi Meena")).toHaveCount(0);
    await expect(page.getByText("Hidden Homes")).toHaveCount(0);
    expect(problems).toEqual([]);
  }
});

test("the public profile follows the device's light and dark mode", async ({ browser }) => {
  const asha = await makePerson("Neha Jain", {}, { shownOnWeb: true });
  const colours = async (colorScheme: "light" | "dark") => {
    const page = await browser.newPage({ colorScheme });
    await page.goto(`/u/${asha.shareCode}`);
    return page.getByRole("heading", { level: 1 }).evaluate((heading) => getComputedStyle(heading).color);
  };
  expect(await colours("dark")).not.toEqual(await colours("light"));
});
