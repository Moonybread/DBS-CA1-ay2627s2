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

function updateReview(token) {
  const rating = getRating();
  const reviewText = document.getElementById("reviewText").value;

  fetch("/api/review/update", {
    method: "PUT",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${token}`
    },
    body: JSON.stringify({
      reviewId: review.reviewId,
      rating: rating,
      reviewText: reviewText
    })
  })
  .then(response => response.json())
  .then(data => {
    if (data.success) {
      showMessage(data.message, "success");
      localStorage.removeItem("selectedReview");
      setTimeout(() => {
        window.location.href = "/review/retrieve/all";
      }, 2000);
    } else {
      showMessage(data.message, "error");
    }
  })
  .catch(error => {
    console.error("Error:", error);
    showMessage("Something went wrong. Please try again.", "error");
  });
}
