// Create review page
// Calls: GET  /api/product/retrieve/all  (fill the product dropdown)
//        POST /api/review/create         body: { productId, rating, reviewText }

let getRating; // function from setupStarPicker() that returns the chosen rating

document.addEventListener("DOMContentLoaded", () => {
  const token = requireLogin();
  if (!token) return;

  getRating = setupStarPicker(null);
  setupCharCount("reviewText", "charCount", 2000);
  loadProducts(token);

  document.getElementById("reviewForm").addEventListener("submit", (e) => {
    e.preventDefault(); // stop the browser reloading the page
    createReview(token);
  });
});

// Fill the dropdown. If the user came from "Write a Review" on a product card,
// that product is pre-selected (goToReview() saved it in localStorage).
async function loadProducts(token) {
  const select = document.getElementById("productSelect");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (!data.success) {
      showMessage(data.message, "error");
      return;
    }
    select.innerHTML =
      `<option value="">-- Choose a product --</option>` +
      data.products
        .map((p) => `<option value="${p.id}">${escapeHtml(p.name)}</option>`)
        .join("");

    const selectedId = localStorage.getItem("selectedProductId");
    if (selectedId) select.value = selectedId;
  } catch (err) {
    showMessage("Failed to load products. Please try again.", "error");
  }
}

async function createReview(token) {
  const productId = document.getElementById("productSelect").value;
  const rating = getRating();
  const reviewText = document.getElementById("reviewText").value;

  // No checks here on purpose: create_review in the database validates
  // everything and its RAISE EXCEPTION message is shown below.
  try {
    const res = await fetch("/api/review/create", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({
        productId: productId === "" ? null : Number(productId),
        rating,
        reviewText,
      }),
    });
    const data = await res.json();

    if (data.success) {
      showMessage(data.message, "success");
      localStorage.removeItem("selectedProductId");
      localStorage.removeItem("selectedProductName");
      setTimeout(() => { window.location.href = "/review/retrieve/all"; }, 1200);
    } else {
      showMessage(data.message, "error"); // e.g. "Rating must be between 1 and 5"
    }
  } catch (err) {
    showMessage("Something went wrong. Please try again.", "error");
  }
}
