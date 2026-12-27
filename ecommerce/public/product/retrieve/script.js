let allProducts = [];

// set when one product is opened, e.g. /product/retrieve?id=1
const productId = new URLSearchParams(window.location.search).get("id");

document.addEventListener("DOMContentLoaded", () => {
  const username = localStorage.getItem("username") || "User";
  document.getElementById("navUsername").textContent = username;

  const token = localStorage.getItem("token");
  if (!token) {
    window.location.href = "/auth/login";
    return;
  }

  if (productId) {
    document.getElementById("pageTitle").textContent = "Product Details";
    document.getElementById("pageSubtitle").textContent = "Product details, reviews and comments";
    ["filterBar", "statsBar", "productGrid"].forEach((id) => {
      document.getElementById(id).classList.add("hidden");
    });
    loadProduct();
  } else {
    loadProducts();
  }
});

// ---------- single product ----------
async function loadProduct() {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch(`/api/product/retrieve/${productId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      renderProduct(data.product);
      renderReviews(data.reviews);
    } else {
      showError(data.message);
    }
  } catch (err) {
    showError("Failed to load product. Please try again.");
  }
}

function renderProduct(p) {
  document.getElementById("productDetails").innerHTML = `
    <div class="product-detail">
      <div class="product-detail-image">🍶</div>
      <div>
        <h2>${escapeHtml(p.name)}</h2>
        <p>${escapeHtml(p.description || "No description available.")}</p>
        <p><strong>Unit Price:</strong> S$${parseFloat(p.unitPrice).toFixed(2)}</p>
        <p><strong>Country:</strong> ${escapeHtml(p.country || "N/A")}</p>
        <p><strong>Product Type:</strong> ${escapeHtml(p.productType || "Bottle")}</p>
        <p><strong>Manufactured On:</strong> ${p.manufacturedOn ? new Date(p.manufacturedOn).toLocaleString() : "N/A"}</p>
        <button class="btn-submit" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">Write a Review</button>
      </div>
    </div>`;
  document.getElementById("singleProduct").classList.remove("hidden");
}

function renderReviews(reviews) {
  const list = document.getElementById("reviewList");

  if (reviews.length === 0) {
    list.innerHTML = `<div class="review-card">No reviews yet for this product.</div>`;
    return;
  }

  list.innerHTML = reviews.map((r) => `
    <div class="review-card">
      <p><strong>Member Username:</strong> ${escapeHtml(r.memberUsername)}</p>
      <p><strong>Rating:</strong> <span class="stars">${"★".repeat(r.rating)}</span></p>
      <p class="review-text"><strong>Review Text:</strong> ${escapeHtml(r.reviewText)}</p>
      <p><strong>Last Updated:</strong> ${new Date(r.updatedAt).toLocaleString()}</p>
      <div class="comments">
        <h4>Comments</h4>
        <div id="commentList-${r.id}"></div>
        <div class="comment-form">
          <textarea id="commentText-${r.id}" placeholder="Add a comment..." aria-label="Add a comment"></textarea>
          <button class="btn-submit" onclick="window.createComment(${r.id})">Post Comment</button>
        </div>
        <div id="commentMessage-${r.id}" class="message hidden"></div>
      </div>
    </div>`).join("");

  reviews.forEach((r) => loadComments(r.id));
}

// ---------- comments ----------
async function loadComments(reviewId) {
  const token = localStorage.getItem("token");
  try {
    const res = await fetch(`/api/comment/retrieve/${reviewId}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      const list = document.getElementById(`commentList-${reviewId}`);
      list.innerHTML = renderComments(data.comments, null, reviewId) || "<p>No comments yet.</p>";
    } else {
      showCommentMessage(reviewId, data.message, "error");
    }
  } catch (err) {
    showCommentMessage(reviewId, "Failed to load comments. Please try again.", "error");
  }
}

// shows the comments under one parent, then calls itself for their replies
// parentId is null for top-level comments
function renderComments(comments, parentId, reviewId) {
  return comments
    .filter((c) => c.parentCommentId === parentId)
    .map((c) => `
      <div class="comment">
        ${c.isDeleted ? `<p class="comment-deleted">This comment was deleted.</p>` : renderComment(c, reviewId)}
        <div class="replies">${renderComments(comments, c.commentId, reviewId)}</div>
      </div>`)
    .join("");
}

function renderComment(c, reviewId) {
  const isMine = c.memberId === Number(localStorage.getItem("memberId"));
  return `
    <p class="comment-head"><strong>${escapeHtml(c.username)}</strong> ${new Date(c.createdAt).toLocaleString()}</p>
    <p class="comment-text">${escapeHtml(c.commentText)}</p>
    <button class="btn-link" onclick="toggleReply(${c.commentId})">Reply</button>
    ${isMine ? `<button class="btn-link btn-link-delete" onclick="deleteComment(${c.commentId}, ${reviewId})">Delete</button>` : ""}
    <div id="replyForm-${c.commentId}" class="comment-form hidden">
      <textarea id="replyText-${c.commentId}" placeholder="Write a reply..." aria-label="Write a reply"></textarea>
      <button class="btn-submit" onclick="window.createComment(${reviewId}, ${c.commentId})">Post Reply</button>
    </div>`;
}

function toggleReply(commentId) {
  document.getElementById(`replyForm-${commentId}`).classList.toggle("hidden");
}

// parentCommentId is only given for a reply
// buttons call window.createComment because document has its own createComment
async function createComment(reviewId, parentCommentId = null) {
  const token = localStorage.getItem("token");
  const textId = parentCommentId ? `replyText-${parentCommentId}` : `commentText-${reviewId}`;
  const textBox = document.getElementById(textId);
  try {
    const res = await fetch("/api/comment/create", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${token}`,
      },
      body: JSON.stringify({ reviewId, parentCommentId, commentText: textBox.value }),
    });
    const data = await res.json();
    if (data.success) {
      textBox.value = "";
      showCommentMessage(reviewId, data.message, "success");
      loadComments(reviewId);
    } else {
      showCommentMessage(reviewId, data.message, "error");
    }
  } catch (err) {
    showCommentMessage(reviewId, "Failed to create comment. Please try again.", "error");
  }
}

async function deleteComment(commentId, reviewId) {
  if (!confirm("Delete this comment?")) return;

  const token = localStorage.getItem("token");
  try {
    const res = await fetch(`/api/comment/delete/${commentId}`, {
      method: "DELETE",
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      showCommentMessage(reviewId, data.message, "success");
      loadComments(reviewId);
    } else {
      showCommentMessage(reviewId, data.message, "error");
    }
  } catch (err) {
    showCommentMessage(reviewId, "Failed to delete comment. Please try again.", "error");
  }
}

function showCommentMessage(reviewId, msg, type) {
  const el = document.getElementById(`commentMessage-${reviewId}`);
  el.textContent = msg;
  el.className = `message ${type}`;
}

// show typed text as text, not html
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text;
  return div.innerHTML;
}

// ---------- all products ----------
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
          <a class="btn-view" href="/product/retrieve?id=${p.id}">View Reviews</a>
          <button class="btn-review" onclick="goToReview(${p.id}, '${encodeURIComponent(p.name)}')">
            ✍️ Write a Review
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