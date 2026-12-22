import { expect, it } from "vitest";
import "@/core/MaskedIp";

it("reveals a masked IP on the first click and follows the link on the second", () => {
  document.body.innerHTML = `
    <a class="masked-ip" role="button" title="Reveal" href="#" data-ip="1.2.3.4" data-url="/staff/ip_addrs?ip=1.2.3.4">a3f9c1-7be2</a>`;
  const link = document.querySelector("a");
  const click = () => {
    const event = new MouseEvent("click", { bubbles: true, cancelable: true });
    link.dispatchEvent(event);
    return event;
  };

  expect(click().defaultPrevented).toBe(true);
  expect(link.textContent).toBe("1.2.3.4");
  expect(link.getAttribute("href")).toBe("/staff/ip_addrs?ip=1.2.3.4");
  expect(link.hasAttribute("role")).toBe(false);

  expect(click().defaultPrevented).toBe(false);
});
