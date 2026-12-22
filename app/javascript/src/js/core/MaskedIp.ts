// First click on a masked IP reveals it, after that it's a regular link. See ApplicationHelper#link_to_ip.
document.addEventListener("click", (event) => {
  const link = (event.target as Element).closest<HTMLAnchorElement>("a.masked-ip");
  if (!link) return;
  event.preventDefault();

  link.textContent = link.dataset.ip;
  link.href = link.dataset.url;
  link.classList.remove("masked-ip");
  link.removeAttribute("role");
  link.removeAttribute("title");
});
