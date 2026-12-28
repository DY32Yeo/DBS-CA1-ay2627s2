const { query } = require("../config/database");

const getSaleOrderItems = async (f) => {
  const result = await query("SELECT * FROM get_sale_order_items($1, $2, $3, $4, $5, $6, $7)", [
    f.startDate, f.endDate, f.gender, f.productType, f.status, f.ageGroup, f.sortBy,
  ]);
  return result.rows;
};

const getSaleOrderSummary = async (f, groupBy) => {
  const result = await query("SELECT * FROM get_sale_order_summary($1, $2, $3, $4, $5, $6, $7, $8, $9)", [
    f.startDate, f.endDate, f.gender, f.productType, f.status, f.ageGroup, f.minSpent, groupBy, f.sortBy,
  ]);
  return result.rows;
};

module.exports = { getSaleOrderItems, getSaleOrderSummary };
