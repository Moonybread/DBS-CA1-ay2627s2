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

async function deleteReview(token) {
  // TODO (you): send the delete.
  //   fetch("/api/review/delete", { method: "DELETE", headers: {...}, body: JSON.stringify({...}) })
  //   - body needs review.reviewId
  //   - if data.success: showMessage(data.message, "success"),
  //                      localStorage.removeItem("selectedReview"),
  //                      hide the confirm button, then go back to /review/retrieve/all after a short delay
  //   - otherwise:       showMessage(data.message, "error")
  //   - in catch:        showMessage("Something went wrong. Please try again.", "error")
}
