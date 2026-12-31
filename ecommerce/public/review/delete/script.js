// Delete review page
// Calls: DELETE /api/review/delete   body: { reviewId }
// The review was saved in localStorage("selectedReview") by the My Reviews page.
// Its comments are removed by ON DELETE CASCADE in the database.

let review;

document.addEventListener("DOMContentLoaded", () => {
  const token = requireLogin();
  if (!token) return;

  review = JSON.parse(localStorage.getItem("selectedReview"));
  if (!review) {
    showMessage("No review selected. Go to My Reviews and click Delete.", "error");
    document.getElementById("deleteCard").classList.add("hidden");
    return;
  }

  // Show the review being deleted so the user can check it's the right one
  document.getElementById("productName").textContent = review.productName;
  document.getElementById("ratingDisplay").textContent = renderStars(review.rating);
  document.getElementById("reviewTextDisplay").textContent = review.reviewText || "(no text)";

  document.getElementById("confirmDelete").addEventListener("click", () => deleteReview(token));
});

function deleteReview(token) {
  fetch("/api/review/delete", {
    method: "DELETE",
    headers: {
      "Content-Type": "application/json",
      "Authorization": `Bearer ${token}`
    },
    body: JSON.stringify({ reviewId: review.reviewId })
  })
  .then(response => response.json())
  .then(data => {
    if (data.success) {
      showMessage(data.message, "success");
      localStorage.removeItem("selectedReview");
      document.getElementById("confirmDelete").classList.add("hidden");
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
