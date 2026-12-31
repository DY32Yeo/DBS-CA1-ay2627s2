// Basic instructions are provided to guide students.
// Students are required to implement any additional code deem necessary
// for their app to work.
const itemHeadings = ["Order ID", "Order Date", "Customer Name", "Gender", "Age Group", "Product Name",
  "Category", "Qty", "Unit Price", "Total Amount", "Status"];

document.addEventListener("DOMContentLoaded", () => {
  const token = localStorage.getItem("token");
  const role = localStorage.getItem("role");

  // Redirect non-admins away
  if (!token || parseInt(role) !== 1) {
    window.location.href = "/auth/login";
    return;
  }

  const username = localStorage.getItem("username") || "Admin";
  document.getElementById("navUsername").textContent = username;

  resetFilters();
});

function formatDate(date) {
  return date.toISOString().split("T")[0];
}

async function loadSummary() {
  const token = localStorage.getItem("token");
  const msgEl = document.getElementById("message");
  const groupBy = document.getElementById("groupBy").value;

  const params = new URLSearchParams({
    startDate: document.getElementById("startDate").value,
    endDate: document.getElementById("endDate").value,
    productType: document.getElementById("productCategory").value,
    gender: document.getElementById("genderFilter").value,
    status: document.getElementById("statusFilter").value,
    ageGroup: document.getElementById("ageGroupFilter").value,
    minSpent: document.getElementById("minSpent").value,
    sortBy: document.getElementById("sortBy").value,
    groupBy,
  });

  try {
    const res = await fetch(`/api/admin/salesOrderSummary?${params}`, {
      headers: { Authorization: `Bearer ${token}` },
    });
    const data = await res.json();
    if (data.success) {
      msgEl.className = "message hidden";
      renderTable(data.rows, groupBy);
      updateStatCards(data.totals);
    } else {
      clearTable();
      showMessage(msgEl, data.message, "error");
    }
  } catch (err) {
    clearTable();
    showMessage(msgEl, "Failed to load data. Please try again.", "error");
  }
}

// columns depend on the group by option
function renderTable(rows, groupBy) {
  const groupNames = { product: "Product", member: "Customer", age_group: "Age Group" };
  const headings = groupBy === "item"
    ? itemHeadings
    : [groupNames[groupBy], "Orders", "Customers", "Qty", "Total Amount", "Avg Order Value"];
  showHeadings(headings);

  document.getElementById("resultCount").textContent = `${rows.length} row(s) found`;

  const tbody = document.getElementById("summaryTableBody");
  if (rows.length === 0) {
    tbody.innerHTML = `<tr><td colspan="${headings.length}" class="table-placeholder">No records match your filters.</td></tr>`;
    return;
  }
  tbody.innerHTML = rows.map(groupBy === "item" ? itemRow : groupRow).join("");
}

function showHeadings(headings) {
  document.getElementById("summaryTableHead").innerHTML =
    headings.map((h) => `<th>${h}</th>`).join("");
}

function itemRow(r) {
  return `
    <tr>
      <td>${r.orderId}</td>
      <td>${new Date(r.orderDatetime).toLocaleString()}</td>
      <td>${escapeHtml(r.customerName)}</td>
      <td>${r.gender}</td>
      <td>${r.ageGroup}</td>
      <td>${escapeHtml(r.productName)}</td>
      <td>${escapeHtml(r.category)}</td>
      <td>${r.quantity}</td>
      <td>${formatMoney(r.unitPrice)}</td>
      <td>${formatMoney(r.totalAmount)}</td>
      <td><span class="status-badge status-${r.status.toLowerCase()}">${r.status}</span></td>
    </tr>`;
}

function groupRow(r) {
  return `
    <tr>
      <td>${escapeHtml(r.groupLabel)}</td>
      <td>${r.orderCount}</td>
      <td>${r.customerCount}</td>
      <td>${r.totalQuantity}</td>
      <td>${formatMoney(r.totalAmount)}</td>
      <td>${formatMoney(r.avgOrderValue)}</td>
    </tr>`;
}

// totals come from the database, undefined when no orders match
function updateStatCards(totals) {
  document.getElementById("statTotalOrders").textContent = totals ? totals.orderCount : 0;
  document.getElementById("statTotalRevenue").textContent = formatMoney(totals ? totals.totalAmount : 0);
  document.getElementById("statTotalCustomers").textContent = totals ? totals.customerCount : 0;
  document.getElementById("statAvgOrder").textContent = formatMoney(totals ? totals.avgOrderValue : 0);
}

function formatMoney(amount) {
  return `S$${parseFloat(amount).toFixed(2)}`;
}

// show typed text as text, not html
function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text;
  return div.innerHTML;
}

function clearTable() {
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  showHeadings(itemHeadings);
  countEl.textContent = "No data loaded";
  tbody.innerHTML = `
    <tr>
      <td colspan="11" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">📊</div>
          <p>Use the filters above and click <strong>Search</strong> to load data.</p>
        </div>
      </td>
    </tr>`;

  // Reset stat cards
  ["statTotalOrders", "statTotalRevenue", "statTotalCustomers", "statAvgOrder"]
    .forEach((id) => {
      document.getElementById(id).textContent = "–";
    });
}

function resetFilters() {
  // orders in the database start from Jan 2025
  document.getElementById("startDate").value = "2025-01-01";
  document.getElementById("endDate").value = formatDate(new Date());
  document.getElementById("productCategory").value = "";
  document.getElementById("sortBy").value = "order_date";
  document.getElementById("genderFilter").value = "";
  document.getElementById("statusFilter").value = "";
  document.getElementById("ageGroupFilter").value = "";
  document.getElementById("groupBy").value = "item";
  document.getElementById("minSpent").value = "";

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// saves the table on the page as a csv file
function exportCSV() {
  const msgEl = document.getElementById("message");
  if (document.querySelector("#summaryTableBody .table-placeholder")) {
    showMessage(msgEl, "No data to export.", "error");
    return;
  }

  const rows = document.querySelectorAll("#summaryTable tr");
  const csv = Array.from(rows).map((row) =>
    Array.from(row.children).map((cell) => csvValue(cell.textContent)).join(",")
  ).join("\n");

  const link = document.createElement("a");
  link.href = URL.createObjectURL(new Blob([csv], { type: "text/csv" }));
  link.download = "sales_order_summary.csv";
  link.click();
  URL.revokeObjectURL(link.href);
  msgEl.className = "message hidden";
}

// quotes keep a value with a comma in one column
function csvValue(text) {
  return `"${text.replace(/"/g, '""')}"`;
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}