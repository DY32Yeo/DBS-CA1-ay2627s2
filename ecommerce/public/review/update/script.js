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
    document.getElementById("reviewForm").addEventListener("submit", updateReview);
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
    document.getElementById("rating").value = review.rating;
    document.getElementById("reviewText").value = review.reviewText;
    document.getElementById("reviewForm").classList.remove("hidden");
}

async function updateReview(e) {
    e.preventDefault();
    const token = localStorage.getItem("token");

    // blank rating is sent as null, the database does the checking
    const rating = document.getElementById("rating").value || null;
    const reviewText = document.getElementById("reviewText").value;

    try {
        const res = await fetch(`/api/review/update/${reviewId}`, {
            method: "PUT",
            headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({ rating, reviewText }),
        });
        const data = await res.json();
        showMessage(data.message, data.success ? "success" : "error");
    } catch (err) {
        showMessage("Failed to update review. Please try again.", "error");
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
