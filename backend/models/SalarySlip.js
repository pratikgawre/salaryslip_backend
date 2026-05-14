const mongoose = require("mongoose");

const salarySlipSchema = new mongoose.Schema({
  employeeId: String,

  employeeName: String,

  month: String,

  year: String,

  annualPackage: Number,

  monthlyPackage: Number,

  netPay: Number,

  pdfFileId: String,

  fileName: String,

  uploadedAt: {
    type: Date,
    default: Date.now,
  },
});

module.exports = mongoose.model(
  "SalarySlip",
  salarySlipSchema,
);