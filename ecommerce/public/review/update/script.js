// Update review page
// Calls: PUT /api/review/update   body: { reviewId, rating, reviewText }
// The review to edit was saved in localStorage("selectedReview") by the My Reviews page.

let getRating;
let review;

document.addEventListener("DOMContentLoaded", () => {
  const token = requireLogin();
  if (!token) return;

  review = JSON.parse(localStorage.getItem("selectedReview"));
  if (!review) {
    showMessage("No review selected. Go to My Reviews and click Update.", "error");
    document.getElementById("reviewForm").classList.add("hidden");
    return;
  }

  // Pre-fill the form with the current values
  document.getElementById("productName").textContent = review.productName;
  document.getElementById("reviewText").value = review.reviewText || "";
  getRating = setupStarPicker(review.rating);
  setupCharCount("reviewText", "charCount", 2000);

  document.getElementById("reviewForm").addEventListener("submit", (e) => {
    e.preventDefault();
    updateReview(token);
  });
});

async function updateReview(token) {
  const rating = getRating();
  const reviewText = document.getElementById("reviewText").value;

  // TODO (you): send the update.
  //   fetch("/api/review/update", { method: ..., headers: {...}, body: JSON.stringify({...}) })
  //   - body needs review.reviewId, rating and reviewText (names must match your controller)
  //   - if data.success: showMessage(data.message, "success"),
  //                      localStorage.removeItem("selectedReview"),
  //                      then go back to /review/retrieve/all after a short delay
  //   - otherwise:       showMessage(data.message, "error")
  //   - in catch:        showMessage("Something went wrong. Please try again.", "error")
  // Hint: compare createReview() in /review/create/script.js — what changes?
}
