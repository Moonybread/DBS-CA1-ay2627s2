let allProducts = [];

document.addEventListener("DOMContentLoaded", () => {
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }
  loadProducts();
});

// =============================================================
// Reviews & comments panel
// Calls: GET    /api/product/retrieve/:id        -> { success, product, reviews }
//        GET    /api/comment/retrieve/:reviewId  -> { success, comments }  (from get_comments)
//        POST   /api/comment/create   body: { reviewId, commentText, parentCommentId }
//        DELETE /api/comment/delete   body: { commentId }
// All the rules (who may comment, reply, delete) are checked by the
// stored procedures; this code only shows their messages.
// =============================================================

let currentProductId = null;

async function openReviews(productId) {
  currentProductId = productId;
  const product = allProducts.find((p) => p.id === productId);
  document.getElementById("modalTitle").textContent = `Reviews – ${product ? product.name : "Product"}`;
  document.getElementById("modalMessage").className = "message hidden";
  document.getElementById("modalBody").innerHTML = `<p class="muted">Loading reviews...</p>`;
  document.getElementById("reviewModal").classList.remove("hidden");

  const token = localStorage.getItem("token");
  try {
    const res = await fetch(`/api/product/retrieve/${productId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (!data.success) {
      showModalMessage(data.message, "error");
      document.getElementById("modalBody").innerHTML = "";
      return;
    }
    renderReviews(data.reviews);
  } catch (err) {
    showModalMessage("Failed to load reviews. Please try again.", "error");
  }
}

function closeReviews() {
  document.getElementById("reviewModal").classList.add("hidden");
  currentProductId = null;
}

function renderReviews(reviews) {
  const body = document.getElementById("modalBody");
  if (reviews.length === 0) {
    body.innerHTML = `<p class="muted">No reviews for this product yet.</p>`;
    return;
  }

  const myUsername = localStorage.getItem("username");
  body.innerHTML = reviews.map((r) => {
    const isMyReview = r.memberUsername === myUsername;
    // The author cannot start a top-level comment on their own review (create_comment
    // enforces this); the form is just hidden here so they don't hit the error.
    const topForm = isMyReview
      ? `<p class="note">This is your review. You can reply to other members' comments on it.</p>`
      : `<div class="comment-form">
           <textarea id="commentText-${r.id}" maxlength="500" placeholder="Write a comment..."></textarea>
           <button onclick="postComment(${r.id})">Comment</button>
         </div>`;
    return `
      <div class="review-block">
        <div class="review-head">
          <span class="review-author">${escapeHtml(r.memberUsername)}</span>
          <span class="review-stars">${"★".repeat(r.rating)}${"☆".repeat(5 - r.rating)}</span>
        </div>
        <p class="review-body">${r.reviewText ? escapeHtml(r.reviewText) : "<em>No text</em>"}</p>
        <div class="muted">${new Date(r.updatedAt).toLocaleString()}</div>
        <div class="comments">
          <div id="comments-${r.id}"><p class="muted">Loading comments...</p></div>
          ${topForm}
        </div>
      </div>`;
  }).join("");

  reviews.forEach((r) => loadComments(r.id));
}

async function loadComments(reviewId) {
  const token = localStorage.getItem("token");
  const box = document.getElementById(`comments-${reviewId}`);
  try {
    const res = await fetch(`/api/comment/retrieve/${reviewId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (!data.success) {
      box.innerHTML = `<p class="muted">${escapeHtml(data.message)}</p>`;
      return;
    }
    box.innerHTML = data.comments.length
      ? renderCommentTree(data.comments, reviewId)
      : `<p class="muted">No comments yet.</p>`;
  } catch (err) {
    box.innerHTML = `<p class="muted">Failed to load comments.</p>`;
  }
}

// get_comments returns a flat list (each comment knows its parentCommentId).
// Build the nesting here: start with top-level comments (parent = null), and
// under each comment draw its replies, then their replies, and so on.
function renderCommentTree(comments, reviewId) {
  const myId = Number(localStorage.getItem("memberId"));

  const renderLevel = (parentId) =>
    comments
      .filter((c) => c.parentCommentId === parentId)
      .map((c) => `
        <div class="comment">
          <div class="comment-head">
            <strong>${escapeHtml(c.username)}</strong>
            <span class="muted">· ${new Date(c.createdAt).toLocaleString()}</span>
          </div>
          <div class="comment-text">${escapeHtml(c.commentText)}</div>
          <div class="comment-actions">
            <button onclick="showReplyForm(${reviewId}, ${c.commentId})">Reply</button>
            ${c.memberId === myId
              ? `<button class="btn-delete" onclick="deleteComment(${c.commentId}, ${reviewId})">Delete</button>`
              : ""}
          </div>
          <div id="replyForm-${c.commentId}"></div>
          <div class="replies">${renderLevel(c.commentId)}</div>
        </div>`)
      .join("");

  return renderLevel(null);
}

function showReplyForm(reviewId, parentCommentId) {
  const slot = document.getElementById(`replyForm-${parentCommentId}`);
  if (slot.innerHTML) { slot.innerHTML = ""; return; } // clicking Reply again closes it
  slot.innerHTML = `
    <div class="comment-form">
      <textarea id="replyText-${parentCommentId}" maxlength="500" placeholder="Write a reply..."></textarea>
      <button onclick="postComment(${reviewId}, ${parentCommentId})">Reply</button>
    </div>`;
  document.getElementById(`replyText-${parentCommentId}`).focus();
}

// Top-level comment: postComment(reviewId)
// Reply:             postComment(reviewId, parentCommentId)
// Not named createComment: inside an inline onclick, the browser finds
// document.createComment (a built-in DOM method) before our function,
// so the buttons would silently do nothing.
async function postComment(reviewId, parentCommentId = null) {
  const textId = parentCommentId ? `replyText-${parentCommentId}` : `commentText-${reviewId}`;
  const commentText = document.getElementById(textId).value;
  const token = localStorage.getItem("token");

  try {
    const res = await fetch("/api/comment/create", {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
      body: JSON.stringify({ reviewId, commentText, parentCommentId }),
    });
    const data = await res.json();
    if (data.success) {
      showModalMessage(data.message, "success");
      if (!parentCommentId) document.getElementById(textId).value = "";
      loadComments(reviewId);
    } else {
      showModalMessage(data.message, "error"); // e.g. "Comment cannot be empty"
    }
  } catch (err) {
    showModalMessage("Something went wrong. Please try again.", "error");
  }
}

async function deleteComment(commentId, reviewId) {
  if (!confirm("Delete this comment? Any replies to it will be deleted too.")) return;
  const token = localStorage.getItem("token");

  try {
    const res = await fetch("/api/comment/delete", {
      method: "DELETE",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${token}` },
      body: JSON.stringify({ commentId }),
    });
    const data = await res.json();
    if (data.success) {
      showModalMessage(data.message, "success");
      loadComments(reviewId);
    } else {
      showModalMessage(data.message, "error"); // e.g. "You can only delete your own comments"
    }
  } catch (err) {
    showModalMessage("Something went wrong. Please try again.", "error");
  }
}

function showModalMessage(msg, type) {
  const el = document.getElementById("modalMessage");
  el.textContent = msg;
  el.className = `message ${type}`;
}

function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text ?? "";
  return div.innerHTML;
}

async function loadProducts() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch("/api/product/retrieve/all", {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      allProducts = data.products;
      renderProducts(allProducts);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load products. Please try again.");
  }
}

function renderProducts(products) {
  const grid = document.getElementById("productGrid");
  const countEl = document.getElementById("productCount");

  countEl.textContent = `Showing ${products.length} product${products.length !== 1 ? "s" : ""}`;

  if (products.length === 0) {
    grid.innerHTML = `
      <div class="no-results">
        <div class="no-results-icon">🔍</div>
        <h3>No products found</h3>
        <p>Try adjusting your search or filter.</p>
      </div>`;
    return;
  }

  grid.innerHTML = products.map((p) => {
    const stockClass = p.stockQuantity === 0 ? "out" : p.stockQuantity < 20 ? "low" : "";
    const stockLabel = p.stockQuantity === 0 ? "Out of Stock" : `${p.stockQuantity} in stock`;
    return `
      <div class="product-card">
        <div class="product-image-wrapper">
          <div class="product-image-placeholder">🍶</div>
          <span class="product-type-badge">${p.productType || "Bottle"}</span>
        </div>
        <div class="product-body">
          <div class="product-name">${p.name}</div>
          <div class="product-description">${p.description || "No description available."}</div>
          <div class="product-country">🌏 Made in ${p.country || "N/A"}</div>
          <div class="product-meta">
            <span class="product-price">S$${parseFloat(p.unitPrice).toFixed(2)}</span>
            <span class="product-stock ${stockClass}">${stockLabel}</span>
          </div>
          <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">
            ✍️ Write a Review
          </button>
          <button class="btn-comments" onclick="openReviews(${p.id})">
            💬 Reviews &amp; Comments
          </button>
        </div>
      </div>`;
  }).join("");
}

function filterProducts() {
  const search = document.getElementById("searchInput").value.toLowerCase();
  const category = document.getElementById("categoryFilter").value;
  const sort = document.getElementById("sortFilter").value;

  let filtered = allProducts.filter((p) => {
    const matchSearch =
      p.name.toLowerCase().includes(search) ||
      (p.description && p.description.toLowerCase().includes(search));
    const matchCategory = !category || p.productType === category;
    return matchSearch && matchCategory;
  });

  if (sort === "price-asc") filtered.sort((a, b) => a.unitPrice - b.unitPrice);
  else if (sort === "price-desc") filtered.sort((a, b) => b.unitPrice - a.unitPrice);
  else if (sort === "name-asc") filtered.sort((a, b) => a.name.localeCompare(b.name));

  renderProducts(filtered);
}

function goToReview(productId, productName) {
  localStorage.setItem("selectedProductId", productId);
  localStorage.setItem("selectedProductName", decodeURIComponent(productName));
  window.location.href = "/review/create";
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}

function showError(msg) {
  const el = document.getElementById("message");
  el.textContent = msg;
  el.className = "message error";
}