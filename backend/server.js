const crypto = require("crypto");
global.crypto = crypto;

const mongoose = require("mongoose");
const cors = require("cors");
const dns = require("dns");
const fs = require("fs");
const express = require("express");
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");

const {
  GridFSBucket,
  MongoClient,
  ObjectId,
} = require("mongodb");

const multer = require("multer");
const os = require("os");
const path = require("path");
const { Readable } = require("stream");

/*
|--------------------------------------------------------------------------
| Models
|--------------------------------------------------------------------------
*/

const Employee = require("./models/Employee");
const SalarySlip = require("./models/SalarySlip");
const User = require("./models/User");

/*
|--------------------------------------------------------------------------
| Load ENV File
|--------------------------------------------------------------------------
*/

const envPath = [
  path.join(process.cwd(), ".env"),
  path.join(process.cwd(), "backend", ".env"),
].find((candidate) => fs.existsSync(candidate));

require("dotenv").config(
  envPath ? { path: envPath } : undefined,
);

/*
|--------------------------------------------------------------------------
| DNS Configuration
|--------------------------------------------------------------------------
*/

const dnsServers = (
  process.env.DNS_SERVERS || "8.8.8.8,1.1.1.1"
)
  .split(",")
  .map((server) => server.trim())
  .filter(Boolean);

if (dnsServers.length) {
  dns.setServers(dnsServers);
}

/*
|--------------------------------------------------------------------------
| App Config
|--------------------------------------------------------------------------
*/

const app = express();

const upload = multer({
  storage: multer.memoryStorage(),
  limits: {
    fileSize: 10 * 1024 * 1024,
  },
});

const port = process.env.PORT || 3000;

function getLanUrls() {
  return Object.values(os.networkInterfaces())
    .flat()
    .filter(
      (address) =>
        address &&
        address.family === "IPv4" &&
        !address.internal,
    )
    .map((address) => `http://${address.address}:${port}`);
}

/*
|--------------------------------------------------------------------------
| MongoDB Atlas Configuration
|--------------------------------------------------------------------------
*/

const fallbackMongoUri =
  "mongodb://127.0.0.1:27017/salary_slip_app";

const configuredMongoUri =
  process.env.MONGODB_URI ||
  process.env.MONGO_URL ||
  fallbackMongoUri;

const mongoUri = configuredMongoUri.includes(
  "<cluster-url>",
)
  ? fallbackMongoUri
  : configuredMongoUri;

const dbName =
  process.env.MONGODB_DB ||
  "salary_slip_app";

/*
|--------------------------------------------------------------------------
| Mongo Client
|--------------------------------------------------------------------------
*/

const client = new MongoClient(mongoUri, {
  serverSelectionTimeoutMS: 10000,
});

let bucket;
let payslips;

/*
|--------------------------------------------------------------------------
| Middlewares
|--------------------------------------------------------------------------
*/

app.use(
  cors({
    origin: "*",
  }),
);

app.use(express.json());

/*
|--------------------------------------------------------------------------
| Basic Routes
|--------------------------------------------------------------------------
*/

app.get("/", (_req, res) => {
  res.send("Salary Slip API Running");
});

app.get("/health", (_req, res) => {
  res.json({
    ok: true,
    db: dbName,
  });
});

/*
|--------------------------------------------------------------------------
| Employee APIs
|--------------------------------------------------------------------------
*/

app.post("/api/employees", async (req, res) => {
  try {

    const employee =
      await Employee.create(req.body);

    res.status(201).json(employee);

  } catch (error) {

    console.error(error);

    res.status(500).json({
      error: error.message,
    });
  }
});

app.get("/api/employees", async (_req, res) => {
  try {

    const employees =
      await Employee.find().sort({
        createdAt: -1,
      });

    res.json(employees);

  } catch (error) {

    console.error(error);

    res.status(500).json({
      error: error.message,
    });
  }
});

/*
|--------------------------------------------------------------------------
| Register API
|--------------------------------------------------------------------------
*/

app.post("/api/register", async (req, res) => {
  try {

    const hashedPassword =
      await bcrypt.hash(
        req.body.password,
        10,
      );

    const user = await User.create({
      username: req.body.username,
      password: hashedPassword,
    });

    res.json(user);

  } catch (error) {

    console.error(error);

    res.status(500).json({
      error: error.message,
    });
  }
});

/*
|--------------------------------------------------------------------------
| Login API
|--------------------------------------------------------------------------
*/

app.post("/api/login", async (req, res) => {
  try {

    const user = await User.findOne({
      username: req.body.username,
    });

    if (!user) {
      return res.status(400).json({
        error: "User not found",
      });
    }

    const isMatch =
      await bcrypt.compare(
        req.body.password,
        user.password,
      );

    if (!isMatch) {
      return res.status(400).json({
        error: "Invalid password",
      });
    }

    const token = jwt.sign(
      {
        userId: user._id,
      },
      "secretkey",
    );

    res.json({
      token,
      userId: user._id,
      username: user.username,
    });

  } catch (error) {

    console.error(error);

    res.status(500).json({
      error: error.message,
    });
  }
});

/*
|--------------------------------------------------------------------------
| Upload Payslip PDF
|--------------------------------------------------------------------------
*/

app.post(
  "/api/payslips",
  upload.single("file"),
  async (req, res, next) => {

    try {

      if (!req.file) {
        return res.status(400).json({
          error: "PDF file is required.",
        });
      }

      const uan = (req.body.uan || "").trim();
      const pan = (req.body.pan || "").trim();
      const aadharNo = (req.body.aadharNo || "").trim();

      if (uan && !/^\d{12}$/.test(uan)) {
        return res.status(400).json({
          error: "UAN must be a 12 digit number.",
        });
      }

      if (aadharNo && !/^\d{12}$/.test(aadharNo)) {
        return res.status(400).json({
          error: "Aadhar No must be a 12 digit number.",
        });
      }

      if (pan && !/^[A-Za-z0-9]{10}$/.test(pan)) {
        return res.status(400).json({
          error: "PAN must be a 10 character alphanumeric code.",
        });
      }

      const metadata = {
        employeeName:
          req.body.employeeName || "",

        employeeId:
          req.body.employeeId || "",

        month:
          req.body.month || "",

        year:
          req.body.year || "",

        designation:
          req.body.designation || "",

        department:
          req.body.department || "",

        location:
          req.body.location || "",

        bankName:
          req.body.bankName || "",

        bankAccount:
          req.body.bankAccount || "",

        uan:
          uan,

        pan:
          pan.toUpperCase(),

        aadharNo:
          aadharNo,

        annualPackage: Number(
          req.body.annualPackage || 0,
        ),

        monthlyPackage: Number(
          req.body.monthlyPackage || 0,
        ),

        netPay: Number(
          req.body.netPay || 0,
        ),

        presentDays: Number(
          req.body.presentDays || 0,
        ),

        totalDays: Number(
          req.body.totalDays || 0,
        ),

        uploadedAt: new Date(),
      };

      const fileId = new ObjectId();

      await new Promise(
        (resolve, reject) => {

          const readStream =
            Readable.from(req.file.buffer);

          const writeStream =
            bucket.openUploadStreamWithId(
              fileId,
              req.file.originalname,
              {
                contentType:
                  req.file.mimetype,
                metadata,
              },
            );

          readStream
            .pipe(writeStream)
            .on("error", reject)
            .on("finish", resolve);
        },
      );

      const result =
        await payslips.insertOne({
          ...metadata,
          pdfFileId: fileId,
          fileName:
            req.file.originalname,
          fileSize:
            req.file.size,
        });

      await SalarySlip.create({
        employeeId:
          metadata.employeeId,

        employeeName:
          metadata.employeeName,

        month:
          metadata.month,

        year:
          metadata.year,

        annualPackage:
          metadata.annualPackage,

        monthlyPackage:
          metadata.monthlyPackage,

        netPay:
          metadata.netPay,

        pdfFileId:
          String(fileId),

        fileName:
          req.file.originalname,
      });

      res.status(201).json({
        id:
          result.insertedId,

        pdfFileId:
          fileId,

        fileName:
          req.file.originalname,
      });

    } catch (error) {

      console.error(error);

      next(error);
    }
  },
);

/*
|--------------------------------------------------------------------------
| Get Payslip History
|--------------------------------------------------------------------------
*/

app.get(
  "/api/payslips",
  async (_req, res, next) => {

    try {

      const rows =
        await payslips
          .find(
            {},
            {
              projection: {
                aadharNo: 0,
                bankAccount: 0,
              },
            },
          )
          .sort({
            uploadedAt: -1,
          })
          .limit(50)
          .toArray();

      res.json(rows);

    } catch (error) {

      console.error(error);

      next(error);
    }
  },
);

/*
|--------------------------------------------------------------------------
| Download PDF
|--------------------------------------------------------------------------
*/

app.get(
  "/api/payslips/:fileId/pdf",
  async (req, res, next) => {

    try {

      const fileId =
        new ObjectId(req.params.fileId);

      const payslip =
        await payslips.findOne({
          pdfFileId: fileId,
        });

      if (!payslip) {
        return res.status(404).json({
          error:
            "Payslip PDF not found.",
        });
      }

      res.setHeader(
        "Content-Type",
        "application/pdf",
      );

      res.setHeader(
        "Content-Disposition",
        `${
          req.query.download === "1"
            ? "attachment"
            : "inline"
        }; filename="${
          payslip.fileName ||
          "salary-slip.pdf"
        }"`,
      );

      bucket
        .openDownloadStream(fileId)
        .pipe(res);

    } catch (error) {

      console.error(error);

      next(error);
    }
  },
);

/*
|--------------------------------------------------------------------------
| Error Handler
|--------------------------------------------------------------------------
*/

app.use((error, _req, res, _next) => {

  console.error(error);

  res.status(500).json({
    error:
      "Server error while saving payslip PDF.",
  });
});

/*
|--------------------------------------------------------------------------
| Start Server
|--------------------------------------------------------------------------
*/

async function startServer() {

  try {

    console.log(
      "Connecting to MongoDB Atlas...",
    );

    /*
    |--------------------------------------------------------------------------
    | Native MongoDB Connection
    |--------------------------------------------------------------------------
    */

    await client.connect();

    console.log(
      "MongoDB Atlas Connected",
    );

    /*
    |--------------------------------------------------------------------------
    | Mongoose Connection
    |--------------------------------------------------------------------------
    */

    await mongoose.connect(mongoUri);

    console.log(
      "Mongoose Connected",
    );

    /*
    |--------------------------------------------------------------------------
    | Database Setup
    |--------------------------------------------------------------------------
    */

    const db = client.db(dbName);

    bucket = new GridFSBucket(db, {
      bucketName: "payslipPdfs",
    });

    payslips =
      db.collection("payslips");

    /*
    |--------------------------------------------------------------------------
    | Start Express Server
    |--------------------------------------------------------------------------
    */

    const server = app.listen(
      port,
      "0.0.0.0",
      () => {

        console.log(
          `Salary slip API running on http://127.0.0.1:${port}`,
        );
        getLanUrls().forEach((url) => {
          console.log(`Mobile/LAN API URL: ${url}`);
        });
      },
    );

    /*
    |--------------------------------------------------------------------------
    | Prevent EXE Auto Close
    |--------------------------------------------------------------------------
    */

    process.stdin.resume();

    /*
    |--------------------------------------------------------------------------
    | Graceful Shutdown
    |--------------------------------------------------------------------------
    */

    process.on(
      "SIGINT",
      async () => {

        console.log(
          "Shutting down server...",
        );

        await mongoose.disconnect();

        await client.close();

        server.close(() => {
          process.exit(0);
        });
      },
    );

  } catch (error) {

    console.error(
      "Failed to start salary slip API:",
      error,
    );

    process.stdin.resume();
  }
}

/*
|--------------------------------------------------------------------------
| Global Error Handlers
|--------------------------------------------------------------------------
*/

process.on(
  "uncaughtException",
  (err) => {
    console.error(
      "Uncaught Exception:",
      err,
    );
  },
);

process.on(
  "unhandledRejection",
  (err) => {
    console.error(
      "Unhandled Rejection:",
      err,
    );
  },
);

/*
|--------------------------------------------------------------------------
| Start Application
|--------------------------------------------------------------------------
*/

startServer();

/*
|--------------------------------------------------------------------------
| Prevent Instant Exit
|--------------------------------------------------------------------------
*/

setInterval(() => {}, 1000);
