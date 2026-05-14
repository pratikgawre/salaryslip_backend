const mongoose = require("mongoose");

const employeeSchema = new mongoose.Schema({
  employeeName: {
    type: String,
    required: true,
  },

  employeeId: {
    type: String,
    required: true,
    unique: true,
  },

  designation: String,

  department: String,

  email: String,

  phone: String,

  bankName: String,

  bankAccount: String,

  pan: String,

  uan: String,

  aadharNo: String,

  createdAt: {
    type: Date,
    default: Date.now,
  },
});

module.exports = mongoose.model(
  "Employee",
  employeeSchema,
);