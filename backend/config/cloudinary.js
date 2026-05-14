const cloudinary = require("cloudinary").v2;

cloudinary.config({
  cloud_name: process.env.dkaor3rov,
  api_key: process.env['391931457161879'],
  api_secret: process.env.ZofrROBCHYn6_CzHB6Q3TJ25B78,
});

module.exports = cloudinary;