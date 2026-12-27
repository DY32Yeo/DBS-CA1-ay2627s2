const reviewId = localStorage.getItem("selectedReviewId");

document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");
    if (!token) {
        window.location.href = "/auth/login";
        return;
    }
    const username = localStorage.getItem("username") || "User";
    document.getElementById("navUsername").textContent = username;

    loadReview();
});

// find the chosen review in the member's own reviews
async function loadReview() {
    const token = localStorage.getItem("token");
    try {
        const res = await fetch("/api/review/retrieve/all", {
            headers: { Authorization: `Bearer ${token}` },
        });
        const data = await res.json();
        if (!data.success) {
            showMessage(data.message, "error");
            return;
        }
        const review = data.reviews.find((r) => r.reviewId === Number(reviewId));
        if (!review) {
            showMessage("Review not found.", "error");
            return;
        }
        showReview(review);
    } catch (err) {
        showMessage("Failed to load review. Please try again.", "error");
    }
}

function showReview(review) {
    document.getElementById("reviewTitle").textContent = `Review ID: ${review.reviewId}`;
    document.getElementById("productName").textContent = review.productName;
    document.getElementById("rating").textContent = "★".repeat(review.rating);
    document.getElementById("reviewText").textContent = review.reviewText;
    document.getElementById("updatedAt").textContent = new Date(review.updatedAt).toLocaleString();
    document.getElementById("reviewDetails").classList.remove("hidden");
}

async function deleteReview() {
    const token = localStorage.getItem("token");
    try {
        const res = await fetch(`/api/review/delete/${reviewId}`, {
            method: "DELETE",
            headers: { Authorization: `Bearer ${token}` },
        });
        const data = await res.json();
        if (data.success) {
            showMessage(data.message, "success");
            document.getElementById("reviewDetails").classList.add("hidden");
            localStorage.removeItem("selectedReviewId");
        } else {
            showMessage(data.message, "error");
        }
    } catch (err) {
        showMessage("Failed to delete review. Please try again.", "error");
    }
}

function showMessage(msg, type) {
    const el = document.getElementById("message");
    el.textContent = msg;
    el.className = `message ${type}`;
}

function logout() {
    localStorage.clear();
    window.location.href = "/auth/login";
}
