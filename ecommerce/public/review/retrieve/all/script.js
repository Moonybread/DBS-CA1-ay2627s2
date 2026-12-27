// My Reviews page
// Calls: GET /api/review/retrieve/all   -> { success, reviews }
// Each review (camelCase from get_reviews):
//   reviewId, productId, productName, rating, reviewText, createdAt, updatedAt

let myReviews = [];

document.addEventListener("DOMContentLoaded", () => {
  const token = requireLogin();
  if (!token) return;
  loadReviews(token);
});

async function loadReviews(token) {
  // TODO (you): fetch GET /api/review/retrieve/all with the Authorization header.
  //   - if data.success: save data.reviews into myReviews, then call renderReviews(myReviews)
  //   - otherwise:       showMessage(data.message, "error")
  //   - in catch:        showMessage("Failed to load reviews. Please try again.", "error")
  // Hint: it is the same shape as loadProducts() in /review/create/script.js
}

function renderReviews(reviews) {
  const list = document.getElementById("reviewList");
  document.getElementById("reviewCount").textContent =
    `You have written ${reviews.length} review${reviews.length !== 1 ? "s" : ""}`;

  if (reviews.length === 0) {
    list.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">✍️</div>
        <h3>No reviews yet</h3>
        <p><a href="/product/retrieve">Browse products</a> you've received and write one.</p>
      </div>`;
    return;
  }

  list.innerHTML = reviews.map((r) => {
    const edited = r.updatedAt && r.updatedAt !== r.createdAt
      ? ` · edited ${new Date(r.updatedAt).toLocaleString()}`
      : "";
    return `
      <div class="card review-item">
        <h3>${escapeHtml(r.productName)}</h3>
        <div class="stars-display">${renderStars(r.rating)}</div>
        <p class="review-text">${r.reviewText ? escapeHtml(r.reviewText) : "<em>No text</em>"}</p>
        <div class="review-date">Posted ${new Date(r.createdAt).toLocaleString()}${edited}</div>
        <div class="btn-row">
          <button class="btn btn-primary" onclick="goTo('update', ${r.reviewId})">Update</button>
          <button class="btn btn-danger" onclick="goTo('delete', ${r.reviewId})">Delete</button>
        </div>
      </div>`;
  }).join("");
}

// Save the chosen review so the update/delete page can show it without another query,
// then open that page. ("update" -> /review/update, "delete" -> /review/delete)
function goTo(page, reviewId) {
  const review = myReviews.find((r) => r.reviewId === reviewId);
  localStorage.setItem("selectedReview", JSON.stringify(review));
  window.location.href = `/review/${page}`;
}
