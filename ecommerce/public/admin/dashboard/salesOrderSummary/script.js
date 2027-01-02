// Admin dashboard: Sales Order Summary
// Calls: GET /api/admin/dashboard/salesOrderSummary?startDate=&endDate=&productType=&gender=
//            &status=&ageGroup=&sortBy=&groupBy=      -> { success, data }
// All filtering, sorting and grouping is done by get_sale_order_summary in the database.

let lastRows = [];        // rows currently shown in the table (used by Export CSV)
let lastGroupBy = "";     // "" = detail rows, otherwise the grouping used

const GROUP_LABELS = {
  product_type: "Product Category",
  gender: "Gender",
  status: "Order Status",
  age_group: "Age Group",
  month: "Month",
};

const DETAIL_HEADERS = ["Order ID", "Order Date", "Customer Name", "Gender", "Product Name",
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

  // Set default date range: last 6 months to today
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
});

// YYYY-MM-DD in the user's local time. (toISOString() uses UTC, which in
// Singapore gives yesterday's date before 8 am.)
function formatDate(date) {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, "0");
  const d = String(date.getDate()).padStart(2, "0");
  return `${y}-${m}-${d}`;
}

// Read the filters from the form into URL parameters (empty = no filter)
function buildParams(groupBy) {
  const filters = {
    startDate: document.getElementById("startDate").value,
    endDate: document.getElementById("endDate").value,
    productType: document.getElementById("productCategory").value,
    gender: document.getElementById("genderFilter").value,
    status: document.getElementById("statusFilter").value,
    ageGroup: document.getElementById("ageGroupFilter").value,
    sortBy: document.getElementById("sortBy").value,
    groupBy: groupBy,
  };
  const params = new URLSearchParams();
  for (const [key, value] of Object.entries(filters)) {
    if (value) params.append(key, value);
  }
  return params.toString();
}

async function fetchSummary(query) {
  const token = localStorage.getItem("token");
  const res = await fetch(`/api/admin/dashboard/salesOrderSummary?${query}`, {
    headers: { Authorization: `Bearer ${token}` },
  });
  return res.json();
}

async function loadSummary() {
  const msgEl = document.getElementById("message");
  const groupBy = document.getElementById("groupBy").value;
  msgEl.className = "message hidden";
  showLoadingRows();

  // No date check here on purpose: get_sale_order_summary validates the
  // parameters and its RAISE EXCEPTION message is shown on the page.
  try {
    // 1. Table rows: detail rows, or grouped rows if a Group By is chosen
    const table = await fetchSummary(buildParams(groupBy));
    if (!table.success) {
      showMessage(msgEl, table.message || "Failed to load data.", "error");
      clearTable();
      return;
    }

    // 2. Stat cards: groupBy 'all' makes the database return ONE row with the
    //    overall totals for the same filters (no calculations here in JS)
    const totals = await fetchSummary(buildParams("all"));
    if (!totals.success) {
      showMessage(msgEl, totals.message || "Failed to load data.", "error");
      clearTable();
      return;
    }

    if (groupBy) renderGroupedTable(table.data, groupBy);
    else renderTable(table.data);
    updateStatCards(totals.data[0]);
  } catch (err) {
    showMessage(msgEl, "Server error. Please try again.", "error");
    clearTable();
  }
}

function setHeaders(headers) {
  document.getElementById("summaryTableHead").innerHTML =
    `<tr>${headers.map((h) => `<th>${h}</th>`).join("")}</tr>`;
}

function money(value) {
  return value !== null && value !== undefined ? `S$${parseFloat(value).toFixed(2)}` : "–";
}

function escapeHtml(text) {
  const div = document.createElement("div");
  div.textContent = text ?? "";
  return div.innerHTML;
}

function showNoResults(colspan) {
  document.getElementById("summaryTableBody").innerHTML = `
    <tr>
      <td colspan="${colspan}" class="table-placeholder">
        <div class="placeholder-content">
          <div class="placeholder-icon">🔍</div>
          <p>No records match your filter criteria.</p>
        </div>
      </td>
    </tr>`;
}

// Detail rows: one row per order item
function renderTable(rows) {
  lastRows = rows;
  lastGroupBy = "";
  setHeaders(DETAIL_HEADERS);

  document.getElementById("resultCount").textContent =
    `${rows.length} record${rows.length !== 1 ? "s" : ""} found`;

  if (rows.length === 0) {
    showNoResults(DETAIL_HEADERS.length);
    return;
  }

  document.getElementById("summaryTableBody").innerHTML = rows.map((row) => {
    const statusClass = {
      COMPLETED: "status-completed",
      PACKING: "status-packing",
      CANCELLED: "status-cancelled",
    }[row.status] || "";

    const orderDate = new Date(row.orderDatetime).toLocaleDateString("en-SG", {
      day: "2-digit", month: "short", year: "numeric",
    });

    return `
      <tr>
        <td><strong>#${row.orderId}</strong></td>
        <td>${orderDate}</td>
        <td>${escapeHtml(row.customerName)}</td>
        <td>${row.gender === "M" ? "Male" : row.gender === "F" ? "Female" : "–"}</td>
        <td>${escapeHtml(row.productName)}</td>
        <td>
          <span class="status-badge" style="background:#e8f4fd;color:#1b6ca8;">
            ${escapeHtml(row.productType || "–")}
          </span>
        </td>
        <td>${row.quantity}</td>
        <td>${money(row.unitPrice)}</td>
        <td><strong>${money(row.totalAmount)}</strong></td>
        <td><span class="status-badge ${statusClass}">${row.status}</span></td>
      </tr>`;
  }).join("");
}

// Grouped rows: one row per group with totals from the database
function renderGroupedTable(rows, groupBy) {
  lastRows = rows;
  lastGroupBy = groupBy;
  const headers = [GROUP_LABELS[groupBy], "Orders", "Customers", "Items Sold", "Total Sales", "Avg per Order"];
  setHeaders(headers);

  document.getElementById("resultCount").textContent =
    `${rows.length} group${rows.length !== 1 ? "s" : ""} (grouped by ${GROUP_LABELS[groupBy].toLowerCase()})`;

  if (rows.length === 0) {
    showNoResults(headers.length);
    return;
  }

  document.getElementById("summaryTableBody").innerHTML = rows.map((row) => {
    let label = row.groupLabel;
    if (groupBy === "gender") label = label === "M" ? "Male" : "Female";
    return `
      <tr>
        <td><strong>${escapeHtml(label)}</strong></td>
        <td>${row.orderCount}</td>
        <td>${row.customerCount}</td>
        <td>${row.quantity}</td>
        <td><strong>${money(row.totalAmount)}</strong></td>
        <td>${money(row.avgOrderValue)}</td>
      </tr>`;
  }).join("");
}

// Stat cards: show the totals row from get_sale_order_summary(..., 'all').
// No rows match the filters -> totals is undefined -> show zeros.
function updateStatCards(totals) {
  document.getElementById("statTotalOrders").textContent = totals ? totals.orderCount : 0;
  document.getElementById("statTotalRevenue").textContent = money(totals ? totals.totalAmount : 0);
  document.getElementById("statTotalCustomers").textContent = totals ? totals.customerCount : 0;
  document.getElementById("statAvgOrder").textContent = money(totals ? totals.avgOrderValue : 0);
}

function showLoadingRows() {
  const tbody = document.getElementById("summaryTableBody");
  document.getElementById("resultCount").textContent = "Loading...";
  tbody.innerHTML = Array(6).fill(0).map(() => `
    <tr class="loading-row">
      ${Array(10).fill(0).map(() => `
        <td><div class="loading-cell" style="width:${60 + Math.random() * 40}%"></div></td>
      `).join("")}
    </tr>`).join("");
}

function clearTable() {
  lastRows = [];
  setHeaders(DETAIL_HEADERS);
  const tbody = document.getElementById("summaryTableBody");
  const countEl = document.getElementById("resultCount");
  countEl.textContent = "No data loaded";
  tbody.innerHTML = `
    <tr>
      <td colspan="10" class="table-placeholder">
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
  const today = new Date();
  const sixMonthsAgo = new Date();
  sixMonthsAgo.setMonth(today.getMonth() - 6);

  document.getElementById("startDate").value = formatDate(sixMonthsAgo);
  document.getElementById("endDate").value = formatDate(today);
  document.getElementById("productCategory").value = "";
  document.getElementById("sortBy").value = "order_date";
  document.getElementById("genderFilter").value = "";
  document.getElementById("statusFilter").value = "";
  document.getElementById("ageGroupFilter").value = "";
  document.getElementById("groupBy").value = "";

  clearTable();
  document.getElementById("message").className = "message hidden";
}

// Export the rows currently in the table as a CSV file
function exportCSV() {
  const msgEl = document.getElementById("message");
  if (lastRows.length === 0) {
    showMessage(msgEl, "Nothing to export. Click Search to load data first.", "error");
    return;
  }

  let headers, lines;
  if (lastGroupBy) {
    headers = [GROUP_LABELS[lastGroupBy], "Orders", "Customers", "Items Sold", "Total Sales", "Avg per Order"];
    lines = lastRows.map((r) => [r.groupLabel, r.orderCount, r.customerCount, r.quantity, r.totalAmount, r.avgOrderValue]);
  } else {
    headers = DETAIL_HEADERS;
    lines = lastRows.map((r) => [
      r.orderId, formatDate(new Date(r.orderDatetime)), r.customerName, r.gender,
      r.productName, r.productType, r.quantity, r.unitPrice, r.totalAmount, r.status,
    ]);
  }

  // Wrap every value in quotes (and double any quotes inside) so commas in names don't break columns
  const toCsvRow = (values) =>
    values.map((v) => `"${String(v ?? "").replace(/"/g, '""')}"`).join(",");
  const csv = [toCsvRow(headers), ...lines.map(toCsvRow)].join("\r\n");

  const blob = new Blob([csv], { type: "text/csv;charset=utf-8;" });
  const link = document.createElement("a");
  link.href = URL.createObjectURL(blob);
  link.download = `sales_order_summary_${formatDate(new Date())}.csv`;
  link.click();
  URL.revokeObjectURL(link.href);
}

function showMessage(el, msg, type) {
  el.textContent = msg;
  el.className = `message ${type}`;
}

function logout() {
  localStorage.clear();
  window.location.href = "/auth/login";
}
