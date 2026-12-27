// Highlights each code block shortly before it scrolls into view. Doing them all
// at once blocks the page for up to a second on long tutorials.
const blocks = document.querySelectorAll('pre > code[class*="language-"]');

const observer = new IntersectionObserver(
  (entries) => {
    for (const { isIntersecting, target } of entries) {
      if (isIntersecting) highlight(target);
    }
  },
  { rootMargin: "50% 0px" }
);

function highlight(block) {
  observer.unobserve(block);
  Prism.highlightElement(block);
}

blocks.forEach((block) => observer.observe(block));

addEventListener("beforeprint", () => {
  blocks.forEach((block) => {
    if (!block.querySelector(".token")) highlight(block);
  });
});
