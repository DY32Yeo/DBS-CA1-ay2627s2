document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");
    if (!token) {
        window.location.href = "/auth/login";
        return;
    }
    const username = localStorage.getItem("username") || "User";
    document.getElementById("navUsername").textContent = username;

    loadReviews();
});

async function loadReviews() {
    const token = localStorage.getItem("token");
    try {
        const res = await fetch("/api/review/retrieve/all", {
            headers: { Authorization: `Bearer ${token}` },
        });
        const data = await res.json();
        if (data.success) {
            renderReviews(data.reviews);
        } else {
            showError(data.message);
        }
    } catch (err) {
        showError("Failed to load reviews. Please try again.");
    }
}

function renderReviews(reviews) {
    const list = document.getElementById("reviewList");

    if (reviews.length === 0) {
        list.innerHTML = `<div class="review-card">You have not written any reviews yet.</div>`;
        return;
    }

    list.innerHTML = reviews.map((r) => `
        <div class="review-card">
            <h3>Review ID: ${r.reviewId}</h3>
            <p><strong>Product Name:</strong> ${escapeHtml(r.productName)}</p>
            <p><strong>Rating:</strong> <span class="stars">${"★".repeat(r.rating)}</span></p>
            <p class="review-text"><strong>Review Text:</strong> ${escapeHtml(r.reviewText)}</p>
            <p><strong>Last Updated:</strong> ${new Date(r.updatedAt).toLocaleString()}</p>
            <div class="review-actions">
                <button class="btn-submit" onclick="goToUpdate(${r.reviewId})">Update</button>
                <button class="btn-delete" onclick="goToDelete(${r.reviewId})">Delete</button>
            </div>
        </div>`).join("");
}

// the update and delete pages read the id from localStorage
function goToUpdate(reviewId) {
    localStorage.setItem("selectedReviewId", reviewId);
    window.location.href = "/review/update";
}

function goToDelete(reviewId) {
    localStorage.setItem("selectedReviewId", reviewId);
    window.location.href = "/review/delete";
}

// show typed text as text, not html
function escapeHtml(text) {
    const div = document.createElement("div");
    div.textContent = text;
    return div.innerHTML;
}

function showError(msg) {
    const el = document.getElementById("message");
    el.textContent = msg;
    el.className = "message error";
}

function logout() {
    localStorage.clear();
    window.location.href = "/auth/login";
}
