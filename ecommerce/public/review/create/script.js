document.addEventListener("DOMContentLoaded", () => {
    const token = localStorage.getItem("token");
    if (!token) {
        window.location.href = "/auth/login";
        return;
    }
    const username = localStorage.getItem("username") || "User";
    document.getElementById("navUsername").textContent = username;

    fillProduct();
    document.getElementById("productId").addEventListener("input", resetTitle);
    document.getElementById("reviewForm").addEventListener("submit", createReview);
});

// product chosen on the products page
function fillProduct() {
    const productId = localStorage.getItem("selectedProductId");
    const productName = localStorage.getItem("selectedProductName");
    if (productId) {
        document.getElementById("productId").value = productId;
        document.getElementById("pageTitle").textContent = `Create Review for ${productName}`;
    }
    localStorage.removeItem("selectedProductId");
    localStorage.removeItem("selectedProductName");
}

function resetTitle() {
    document.getElementById("pageTitle").textContent = "Write a Review";
}

async function createReview(e) {
    e.preventDefault();
    const token = localStorage.getItem("token");

    // blank numbers are sent as null, the database does the checking
    const productId = document.getElementById("productId").value || null;
    const rating = document.getElementById("rating").value || null;
    const reviewText = document.getElementById("reviewText").value;

    try {
        const res = await fetch("/api/review/create", {
            method: "POST",
            headers: {
                "Content-Type": "application/json",
                Authorization: `Bearer ${token}`,
            },
            body: JSON.stringify({ productId, rating, reviewText }),
        });
        const data = await res.json();
        if (data.success) {
            showMessage(data.message, "success");
            document.getElementById("reviewForm").reset();
            resetTitle();
        } else {
            showMessage(data.message, "error");
        }
    } catch (err) {
        showMessage("Failed to create review. Please try again.", "error");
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
