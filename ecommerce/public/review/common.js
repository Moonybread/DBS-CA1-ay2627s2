// Shared helpers for all review pages.
// Each page loads this file first, then its own script.js.

// Show a message box. type is "success" or "error".
function showMessage(msg, type) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = `message ${type}`;
}

// Escape text before putting it into innerHTML,
// so a review containing <script> is shown as text, not run.
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text ?? "";
  return div.innerHTML;
}

// 4 -> "★★★★☆"
function renderStars(rating) {
  return "★".repeat(rating) + "☆".repeat(5 - rating);
}

// Turn the 5 star buttons into a rating picker.
// Returns a function that gives the currently chosen rating (or null).
function setupStarPicker(initialRating) {
  let rating = initialRating ?? null;
  const stars = document.querySelectorAll(".star");

  const paint = () => {
    stars.forEach((s) => {
      s.classList.toggle("active", rating !== null && Number(s.dataset.value) <= rating);
    });
  };

  stars.forEach((s) => {
    s.addEventListener("click", () => {
      rating = Number(s.dataset.value);
      paint();
    });
  });

  paint();
  return () => rating;
}

// Live "123 / 2000" counter under a textarea
function setupCharCount(textareaId, countId, max) {
  const ta = document.getElementById(textareaId);
  const count = document.getElementById(countId);
  const update = () => { count.textContent = `${ta.value.length} / ${max}`; };
  ta.addEventListener("input", update);
  update();
}

// Redirect to login if there is no token; fill in the navbar username.
// Returns the token.
function requireLogin() {
  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return null;
  }
  document.getElementById("navUsername").textContent = localStorage.getItem("username") || "User";
  return token;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
