const adminModel = require("../models/adminModel");

const getSalesOrderSummary = async (req, res) => {
  const { startDate, endDate, gender, productType, status, ageGroup, minSpent, groupBy, sortBy } = req.query;

  // empty filter becomes null, which means no filter
  const filters = {
    startDate: startDate || null,
    endDate: endDate || null,
    gender: gender || null,
    productType: productType || null,
    status: status || null,
    ageGroup: ageGroup || null,
    minSpent: minSpent || null,
    sortBy,
  };

  try {
    // one row of totals for the stat cards
    const totals = await adminModel.getSaleOrderSummary(filters, "overall");
    const rows = groupBy === "item"
      ? await adminModel.getSaleOrderItems(filters)
      : await adminModel.getSaleOrderSummary(filters, groupBy);
    res.json({ success: true, rows, totals: totals[0] });
  } catch (err) {
    console.error(err);
    res.status(400).json({ success: false, message: err.message });
  }
};

module.exports = { getSalesOrderSummary };
