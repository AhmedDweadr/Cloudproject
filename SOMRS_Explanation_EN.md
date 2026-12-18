# The SOMRS Project, Fully Explained

> **Update, 18 December 2026 (after the bonus):** this file describes the core project as submitted. Since the AI Agent and MCP bonus, the site is served over **HTTPS** at `https://somrs-aiu.duckdns.org` (Caddy with a Let's Encrypt certificate), **port 80 is closed** so only **443 and 22** are open, there are **5 containers** (caddy, web, db, mcp, agent), and the acceptance test has **45 of 45** checks. The current demo guide is `docs/SOMRS_Demo_Guide_AR.pdf`, and the bonus is documented in `README.md`.

This file is for the whole team. Read it once from start to end and you will understand the project well enough to explain it, even with no cloud background. It contains no code.

**Contents**

1. What is this project?
2. What does the instructor want from us?
3. The vocabulary in simple words
4. The big picture: how does it work?
5. The story from start to finish
6. Every part in detail
7. How did we test it?
8. We broke it, then fixed it
9. Our decisions: why this and not that?
10. Cost
11. Weaknesses of the project
12. Who explains what?
13. Discussion questions and answers
14. Summary

---

# 1) What is this project?

## The problem

Imagine you are at university and the air conditioner is broken. What do you do? You tell someone from security, or you send a message to a WhatsApp group. Then:

- The message gets lost in the chat.
- Nobody knows who is responsible.
- You do not know whether anyone saw it, or whether it was fixed.
- A week later, someone else reports the same problem.

## The solution

A simple website called **SOMRS**, short for Smart Organization Maintenance Reporting System. It works for any organization: a university, a company or an office.

Each problem gets **one record** that holds what is broken, where it is, a photo, and its current status.

## Who uses it?

**The first type is the reporter**, a student or an employee. Reporters do two things:

- **Submit a report.** They write a title, a description and a location, and choose a category: electrical, plumbing, air conditioning, furniture, cleaning or other. They can add a photo. After sending, the site gives them a **report number**.
- **Track the report.** They enter that number and see the current status and the date of every change.

**The second type is the maintenance staff.** They sign in with a password and do three things:

- See all reports and their photos.
- Filter them, for example plumbing only, or pending only.
- Change the status of a report.

## The three statuses

| Status | Meaning |
|---|---|
| **Pending** | The report arrived and nobody has started on it |
| **In Progress** | Someone is working on it |
| **Resolved** | It is fixed |

Every time the status changes, the system also records **when** it changed, so the reporter can see the full history.

## A very important point

The website is **simple on purpose**. This is a Cloud Computing course, so the instructor is not grading how the site looks. The grade is about **how we deployed it, how we secured it, how we keep the data safe, and how we bring it back if it fails.**

---

# 2) What does the instructor want from us?

The team must have **exactly 6 members**, and the project is worth **20 marks**. There are 8 main requirements, called R1 to R8:

| Requirement | What is asked? | What did we do? |
|---|---|---|
| **R1** Server | Run the project on a real AWS server, not only on our own computer | One running server; anyone on the internet can open the site |
| **R2** Network | Build our own network with one open part and one closed part, and prove one allowed path and two blocked paths | Built the whole network from scratch and tested both allowed and blocked paths |
| **R3** Permissions | Control who can do what, without putting secret keys on the server | The server gets its permissions from AWS automatically; we tested one allowed and one refused action |
| **R4** Disk | Keep data on a separate disk, take a copy and restore it | A 10 GB disk for the database; we took a copy and really restored it |
| **R5** File storage | Store files in S3, keep old versions, share them safely | Photos are private in S3 and open only through a temporary link |
| **R6** Docker | At least two parts working together | One container for the site, one for the database |
| **R7** Automation | Use AWS commands and write scripts | 8 ready scripts |
| **R8** Operations and cost | Monitor the server, break something and recover it, estimate the cost | Two failure experiments and a cost table |

We also need a report, three decisions compared with evidence, eight tests, and a 12 to 15 minute presentation where everyone speaks.

## The project has three milestones

| Milestone | Week | What is needed |
|---|---|---|
| **A** | 11 | The proposal: problem, users, first diagram, first cost estimate, team names |
| **B** | 13 | Show that the project runs on our own computer and that the server and network exist |
| **C** | 14 | The final submission |

A and B are required, but they **carry no marks of their own**. All marks come from the final work and the discussion.

## What do we hand in?

- All the source code and Docker files.
- A README that tells a stranger how to run, test and remove the project.
- The architecture diagram.
- Screenshots from AWS proving that things are running.
- A report of 5 to 10 pages.
- Test results, the cost table and references.
- **A table of who did what.**
- **An AI-use declaration.**

## The instructor's rules

- Never upload passwords or secret keys to Git.
- Never open the database to the internet.
- Use test data, not real people's data.
- Do not start paid services without permission.
- If the lab blocks something, say so honestly and explain what we did instead.
- **Screenshots alone are not enough.** We must be able to explain things and repeat them.

## How are the marks divided?

| Part | Marks |
|---|---|
| Problem, architecture and research | 3 |
| Server, network and permissions | 4 |
| Storage and backup | 4 |
| Docker | 4 |
| Commands, monitoring and cost | 2 |
| Testing and documentation | 2 |
| Individual understanding and discussion | 1 |

The last mark looks small, but the requirements say that **your discussion and contribution may change your own mark**. That is why everyone must understand everything.

## The lab environment

We work on **AWS Academy Learner Lab**, an AWS account for students. It has limits you should know:

- A session lasts **4 hours at most**, then the server stops by itself. The data is not lost.
- Every time the server stops and starts, **its IP address changes**.
- **We cannot create new permissions**, so we use a ready-made one called LabRole.
- The credit is limited, so we choose the cheapest option that works.

---

# 3) The vocabulary in simple words

Read this part carefully. Once it is clear, everything else is easy.

## The cloud

**Cloud:** instead of buying a server and keeping it in a room, we rent one from a large company and control it over the internet.

**AWS:** Amazon Web Services, the company we rent from.

**Region and Availability Zone:** a Region is an area of the world where AWS has buildings. Ours is Northern Virginia in the United States, called us-east-1. A Zone is a part of that Region made of one or more data centers. Ours is us-east-1a.

## The server

**EC2:** the computer we rent. It has a processor, memory and a disk like any computer, but no screen.

**t3.small:** the size of that computer. It has 2 GB of memory.

**Amazon Linux 2023:** its operating system, like Windows but for servers.

**SSH:** a secure way to control the server from your own computer.

## The network

Think of the network as a **gated residential compound**:

| Term | In the compound | What it really is |
|---|---|---|
| **VPC** | The whole compound inside its wall | Our private network in AWS, shared with nobody |
| **Subnet** | One area inside the compound | One part of the network |
| **Public subnet** | An area with a road to the main street | A part connected to the internet |
| **Private subnet** | An inner area with no road outside | A part not connected to the internet |
| **Internet Gateway** | The compound's main gate | What connects the network to the internet |
| **Route table** | The road signs | A table that decides where traffic goes |
| **Security Group** | The guard at the building door | Rules that decide who can reach the server |
| **Port** | An apartment number | Each service on the server has a door number |
| **IP address** | The street address | The number of each device on the network |

**The ports that matter to us:**

- **80:** the website door. Open to everyone.
- **22:** the server control door (SSH). Open to one computer only.
- **3306:** the database door. **Fully closed** from outside.

## Storage

**EBS:** a hard disk attached to the server. The database lives on it.

**Snapshot:** a full copy of a disk at one moment. If the disk fails, we make a new disk from the copy.

**S3:** similar to Google Drive. It stores files online, and we keep the report photos there.

**Bucket:** the main folder in S3.

**Versioning:** if a file is changed or deleted, the old version is kept.

**Pre-signed URL:** a temporary link to a photo. It works for 5 minutes and then expires.

## Docker

**Docker:** imagine moving a whole kitchen from one house to another. Instead of moving each item, you pack everything in one shipping container, put it down anywhere, and it works exactly as before. Docker does this with software.

**Image:** the ready recipe or template.

**Container:** a running copy of that template.

**Dockerfile:** the list of steps that builds the template.

**Docker Compose:** the conductor. It starts all the containers in the right order and connects them.

**Health check:** every few seconds it asks the container, "Are you OK?"

**Restart policy:** if a container crashes, start it again automatically.

## Permissions

**IAM:** the AWS permission system. It decides who can do what.

**Role:** like an ID badge. Whoever wears it gets its permissions. Our server wears a badge called **LabRole**.

**Access keys:** permanent secret keys. They are very dangerous if stolen, so **we do not use them on the server**.

## The website

| Term | Meaning |
|---|---|
| **PHP** | The programming language of our site |
| **Apache** | The program that receives browser requests and returns pages |
| **MySQL** | The database program; it stores data in tables |
| **HTTP** | The language a browser uses to talk to a site |
| **HTTPS** | The same, but encrypted so nobody can spy on it |
| **Validation** | Checking data before saving it |
| **Session** | The site remembers you after you sign in, until you sign out |

## Security

| Term | Meaning |
|---|---|
| **SQL injection** | An attack: typing database commands into a normal field to steal data |
| **XSS** | An attack: typing code into a field so that it runs in someone else's browser |
| **Encryption** | Turning data into unreadable text for anyone without the key |
| **Least privilege** | Give each person or program only the permissions it needs |
| **IMDSv2** | The service that gives the server its temporary permit; this version is safer |

## Operations

| Term | Meaning |
|---|---|
| **AWS CLI** | Controlling AWS with typed commands instead of the mouse |
| **AWS Console** | The AWS website where you click with the mouse |
| **CloudWatch** | An AWS service that monitors the server, such as its processor use |
| **Git** | Saves every version of the code and who changed what |
| **Deploy** | Move the project to the server and start it |
| **Provision** | Build the server and the network themselves |

---

# 4) The big picture: how does it work?

## What is it made of?

From the outside in, like Russian dolls:

1. **An AWS account** in Northern Virginia.
2. Inside it, **our private network** (the VPC).
3. Inside that, **the part open to the internet** (the public subnet).
4. Inside that, **the server** (EC2).
5. Inside that, **Docker**.
6. Inside that, **two containers**: one for the site and one for the database.

Two kinds of storage go with them:

- **An EBS disk** attached to the server, holding the database.
- **S3**, completely outside the server, holding the photos.

## The journey of a report

Suppose you are a student and you find a leaking tap:

1. **You open the site** on your phone using the server's address.
2. The request reaches the **network gate** (Internet Gateway).
3. The **road signs** (route table) are what connect the open part of the network to that gate.
4. The **guard** (Security Group) asks which door you want. Door 80? Come in. If you had asked for the database door, you would be refused.
5. The request reaches the **server** and is passed to the **site container**.
6. You fill in the form, add a photo and press send.
7. The site **checks everything**: Is there a title? Is the category valid? Is the file really a photo? Is it under 5 MB?
8. If all is well, the site gives the photo a **long random name** and uploads it to **S3**.
9. Then it saves the report in the **database**, together with its first status, Pending.
10. The site shows you **your report number**.

## The journey of a staff member

1. They open the staff page and enter the password.
2. The site loads all reports from the database.
3. To show a photo, the site asks for a **temporary link** to S3 that lasts 5 minutes.
4. They change the status to In Progress.
5. The site updates the report **and records the change and its time** in the history.
6. You enter your report number and see that the status has changed.

## The journey of a photo

This part shows our security idea best:

1. You choose a photo on your phone.
2. The site **looks inside the file itself** to confirm that it is a JPEG or PNG image. Another file with a changed name is rejected.
3. The site throws away the original name and gives the photo a random name of 32 letters and digits. Why? So nobody can guess it, and so two photos with the same name do not overwrite each other.
4. It uploads the photo to S3, encrypted.
5. The database stores **only the name**.
6. When a staff member opens the dashboard, the site first confirms they are signed in.
7. It creates a 5-minute link for that photo only.
8. The staff member's browser uses the link to get the photo directly from S3.
9. After 5 minutes the link dies. If someone copied and shared it, it no longer opens.

## What happens when the lab is closed and reopened?

**When it closes:** the server stops and the site does not open. The disk, S3 and the network all stay.

**When it reopens:** the server starts with a new address. The disk attaches by itself, Docker starts by itself, the containers come back by themselves, and all reports are still there. Nothing needs to be rebuilt.

## Our addresses

We have three layers of addresses:

| Layer | Address | Who can reach it |
|---|---|---|
| The site on the internet | Changes at every start | Everyone |
| The server inside our network | 10.0.1.252 | Only what is inside the network |
| The site inside Docker | 172.20.0.10 | Through the server |
| The database inside Docker | 172.20.0.11 | Only the site |

---

# 5) The story from start to finish

**Stage 1: the idea and the proposal.**
We wrote a proposal with the problem and the design. At that time we planned to use Flask (Python) and the PostgreSQL database.

**Stage 2: we changed the tools.**
When work began, we used **PHP and MySQL** instead. The site is made of simple pages and forms, and these tools suit that well. The report states this change openly.

**Stage 3: we ran it on our own computer first.**
We built the two containers on one computer, joined them with a network and gave each a fixed address. We confirmed that a report could be sent and saved.

**Stage 4: we added photo uploads to S3.**
The site now stores photos in S3 instead of on the server.

**Stage 5: we decided to work in the lab.**
We considered a personal AWS account, then returned to Learner Lab because it is what the course asks for and costs us nothing.

**Stage 6: we built everything on AWS from scratch.**
The network, server, disk and S3 were all created by a script. Then we moved the project over and started it, and the site opened on the internet.

**Stage 7: we tested the backups.**
We made copies and restored them in three different ways, and confirmed that the data came back the same.

**Stage 8: we tested everything.**
We wrote a script that runs 35 tests by itself. All of them passed.

**Stage 9: we broke it and fixed it.**
We crashed the site once and stopped the database once, and measured how long recovery took.

**Stage 10: documentation.**
The report, the presentation, the README, and saving the project in Git.

## Problems we met and solved

This matters, because a common question is: **what problems did you face?**

**Problem 1: the container could not get its S3 permission.**
The server gets its permission from an internal AWS service. By default that service answers only the server itself, and the container is one step further away. We raised the allowed number of steps (the hop limit) from 1 to 2.

**Problem 2: a missing tool on the server.**
While building on the server, we found that Docker needed a tool called Buildx. We installed it and continued.

**Problem 3: the address changed suddenly.**
After we stopped and started the server, the site seemed to be down. In fact the server was running, but **its address had changed**. We wrote a script that finds the new address automatically.

**Problem 4: the browser would not open the site.**
Most likely, Firefox was trying to use https, and our site has only http. The fix is to type http before the address ourselves.

**Problem 5: a test that passed for the wrong reason.**
One security test was passing, and we found that it **never actually sent the report**. It passed without testing anything. We corrected it and ran it again. The lesson: do not trust a passing test until you know why it passes.

**Problem 6: pages hang when the database is down.**
We found this while stopping the database on purpose. Instead of showing an error, the site keeps waiting. This is still there, and we list it as a weakness.

---

# 6) Every part in detail

## 6.1) The server (EC2)

We rented one computer from AWS:

| Item | Value | Why? |
|---|---|---|
| Size | t3.small, 2 GB of memory | The containers use only about 385 MB, so it is enough and cheap |
| System | Amazon Linux 2023 | Made for AWS, and free |
| Location | Northern Virginia, us-east-1a | One of the Regions the lab allows |
| System disk | 8 GB | For the system and Docker |
| Data disk | 10 GB | For the database only |

**Why one server?** The instructor's own core design uses one, and it is cheaper and simpler. The drawback is that if it fails, the whole site fails.

**How did we prepare it?** In this order:

1. We rented the server and placed it in the open part of the network.
2. We attached the second disk, formatted it and linked it to a folder called data.
3. We made the disk attach **by itself** every time the server starts.
4. We installed Docker and made it start with the server.
5. We copied the project over and created a settings file with random passwords.
6. We started the containers.

**How do we monitor it?**

- AWS runs **two checks** on the server all the time: is the machine healthy, and does the system respond? Both pass.
- **CloudWatch** shows processor use. The peak was **65%** while building the project, and the average afterwards was **below 7%**. The server is comfortable.
- **Docker** shows the state of each container and how much memory it uses.
- **Logs:** each container writes down what happens in it, so we read them when something goes wrong.

## 6.2) The network

We made our own network and split it into two parts:

| Part | Addresses | What is in it? |
|---|---|---|
| The whole network (VPC) | 10.0.0.0/16 | Everything |
| The open part (public) | 10.0.1.0/24 | The server |
| The closed part (private) | 10.0.2.0/24 | Nothing |

**A question you should expect: why is the closed part empty?**
The server needs the internet to download software, and the closed part has no internet. The requirements ask us only to create it and explain it, as a place reserved for internal services later.

**Another one: what makes one part open and the other closed?**
The route table. The open part has a line saying: anything going to the internet, leave through the gate. The closed part does not have that line.

**What does 10.0.0.0/16 mean?**
It is the size of the network. **The bigger the number after the slash, the smaller the network:**

- **/16** means about 65 thousand addresses. That is the whole network.
- **/24** means 256 addresses. That is each part inside it. AWS keeps 5 of them for itself.

**Why do the addresses start with 10?** These are reserved for private networks and do not work on the internet. They are like room numbers in a hotel: they make sense only inside.

**We built the network in this order:**

1. The large network itself.
2. Two parts inside it: open and closed.
3. The gate, connected to the network.
4. A route table for the open part, with a road to the internet.
5. A route table for the closed part, with no road to the internet.
6. A shortcut to S3.
7. The security rules.

**The S3 endpoint** is that shortcut: a free road between our network and S3 that does not go through the internet.

**We did not build a NAT Gateway.** It lets a closed part reach the internet without letting anyone in. But it costs money, our closed part is empty, and the instructor said it is not required.

**What if we removed the gate?** The site would disappear from the internet at once, even with the server running.

## 6.3) The guard at the door (Security Group)

We have only two rules for coming in:

| Door | Who may enter? | Why? |
|---|---|---|
| 80 | Everyone | For the website |
| 22 | One team computer only | To control the server |

Everything else is **refused automatically**, including the database door.

**So the database is protected twice:**

1. The guard has no rule that allows it.
2. Even if the guard allowed it, Docker itself does not open that door to the outside.

**The Security Group has a memory (it is stateful).** If it lets a request in, the reply goes out without needing another rule.

**There is a second guard called a NACL.** It stands at the edge of the whole area rather than at the server, and it has no memory. We left it on its default settings because the first guard is enough.

**Why SSH from one computer only?** Programs on the internet spend all day trying to get into any server with that door open. If they cannot see the door, they cannot try.

**We tested it** with three paths from outside. The site **opened**, the database **did not**, and SSH from an unknown computer **did not**. The instructor asked for one allowed path and two blocked ones, and that is exactly what we showed.

## 6.4) Permissions (IAM)

**The question:** the site must upload photos to S3, so it needs permission. How do we give it?

**The wrong way:** write secret keys in the code. If the code leaks, anyone can take the keys.

**Our way:** the server wears a badge called LabRole. AWS gives it a **temporary** permit that renews itself. No key is stored, so there is none to steal.

**We tested both sides:**

- **Allowed:** the server lists the photos in S3. It worked.
- **Refused:** the server tries to create a new AWS user. It was denied.

**The permission matrix** shows who needs what and where they get it:

| Who? | What do they need? | Where does it come from? |
|---|---|---|
| The team | Build and manage everything | The lab account, with a temporary permit that changes every session |
| The server | Read and write photos in S3 | LabRole |
| A staff browser | See one photo for 5 minutes | The temporary link |
| A reporter's browser | Nothing in AWS | Not needed |

**How does the permit reach the site?** Every AWS server has an internal service that hands out its permit. The site asks, the service replies with a temporary permit, and the site uses it to upload the photo. All of this happens automatically.

**For safety** we use version 2 of that service (IMDSv2), which asks for proof before giving the permit.

**A weakness to admit:** the lab does not let us make our own badge, and LabRole allows more than we need. In a real company we would make a badge that opens our bucket only.

## 6.5) The disk (EBS)

We put the database on a **separate** 10 GB disk, not on the system disk.

**Why?** There are three places to keep data, and they last for different lengths of time:

| Place | If the container is deleted | If the server stops | Can we copy it on its own? |
|---|---|---|---|
| Inside the container | **The data is lost** | Kept | No |
| Docker volume | Kept | Kept | No, it sits on the system disk |
| **Separate EBS disk** | **Kept** | **Kept** | **Yes, with a snapshot** |

We chose the last one.

**How did we do it?**

1. We created an empty 10 GB disk in the **same zone** as the server. It must be the same zone, or it cannot be attached.
2. We attached it to the server.
3. We formatted it with a file system called XFS.
4. We linked it to a folder and made MySQL write all its files there.

**The result:** the database container can be deleted and recreated a hundred times, and the data stays safe on the disk. It is like changing your computer and moving the old hard drive into the new one.

**We really tried it:**

- We deleted and recreated the containers: **7 of 7 reports** stayed.
- We stopped and started the server: **3 of 3 reports** stayed (there were only 3 at that time).

## 6.6) Photo storage (S3)

The photos are in a **private bucket** with five protections:

1. **Closed to the internet.** It cannot be made public, even by mistake.
2. **Keeps old versions** (versioning).
3. **Encrypted** while stored.
4. **Refuses any unencrypted connection.**
5. **Random, long photo names** that nobody can guess.

**Then how do staff see a photo?**
The site creates a **temporary link that lasts 5 minutes**, like a ticket that expires. Anyone who tries without the ticket is refused.

**There are two folders:** one for photos and one for database copies.

**Why not keep photos in the database?** It would grow and slow down. The database keeps **only the photo's name**, and the photo itself is in S3.

**How did we test versioning?** We uploaded a photo, then uploaded a broken file over it with the same name. Normally the photo would be lost. S3 had kept the old one, so we restored it and compared it with the original: **exactly identical**.

**Why 5 minutes?** Long enough for staff to see the photo, and short enough to limit leaks.

**EBS or S3? The difference in short:**

| | EBS | S3 |
|---|---|---|
| **Similar to** | A hard drive inside a computer | Google Drive |
| **Connected to** | One server only | Anything with permission |
| **Good for** | A database that reads and writes constantly | Files uploaded once and viewed many times |
| **We keep in it** | The database | Photos and backups |

## 6.7) Docker

We have **two containers**:

| | The site | The database |
|---|---|---|
| **Name** | somrs-web | somrs-db |
| **Contains** | PHP and Apache | MySQL 8 |
| **Job** | Pages, checking data, uploading photos | Saving reports |
| **Address** | 172.20.0.10 | 172.20.0.11 |
| **Open to the internet?** | Yes, door 80 | **No** |
| **Health check** | Tries to talk to the database | Asks MySQL if it is awake |
| **If it crashes** | Comes back by itself | Comes back by itself |

**Why two and not one?** Each has its own job. We can update the site without touching the database, and keep the database away from the internet.

**What happens when we start the project?** In order:

1. Docker creates the internal network.
2. It starts the database first.
3. Every 5 seconds it asks the database: are you ready? The first time takes longer, because the tables are being created.
4. Once the answer is yes, it starts the site.
5. Every 10 seconds it asks the site: can you see the database?
6. When both are fine, Docker shows **healthy** next to them.

**Why does the site's check talk to the database?** The site may be running but unable to see the database, in which case it is not really working. This check proves that **both work together**.

**Why fixed addresses (10 and 11)?** So the site always knows where the database is, and the explanation is clearer. Using names instead of numbers would also work and is more flexible.

**We made three improvements:**

1. **A two-stage build (multi-stage).** Like cooking in the kitchen and serving only the plate, without the pots. The first stage prepares the libraries and the second takes only the result. **Result:** the size fell from 659 to 574 MB, which is 13% smaller.
2. **Ordering the steps for caching.** If we change a page, we do not reinstall everything. **Result:** 1 second instead of 30.6.
3. **Start order.** The site does not start until the database is really ready.

**Where are the passwords?** In a secret file on the server only. Git is told never to include it.

## 6.8) The website itself

Three main pages:

- **The report page:** the form that reporters fill in.
- **The tracking page:** enter a number and see the status and history.
- **The staff page:** protected by a password, with all reports and filters.

**What does the site check before saving a report?**

| Field | Rule |
|---|---|
| Title | Required, up to 150 characters |
| Description | Required |
| Location | Required, up to 150 characters |
| Category | Must be one of our six |
| Photo | Optional, JPEG or PNG, up to 5 MB |

**These checks run on the server, not only in the browser.** Why? Because anyone with some knowledge can get around browser checks.

**What if the photo fails to upload?** The report is not saved at all, and the user is asked to try again. This way we never have a report with a missing photo.

**Staff sign-in:** they type the password, the site compares it, and if it is right the site remembers them until they sign out. The password is not in the code. It is in the secret settings file.

Two more pages work behind the scenes: one fetches a photo for staff, and one is the health check.

## 6.9) The database

Only two tables:

**The reports table:** number, title, description, location, category, photo name, status and time sent.

**The status history table:** each row has a report number, the new status and the time. This is what lets a reporter see everything the report went through.

**The two are linked by the report number,** so one report has several rows in the history.

**Example:** report number 20 about a broken air conditioner.

The reports table has **one row**: number 20, broken air conditioner, Building A, air conditioning, In Progress.

The history table has **two rows**:

| Report number | Status | Time |
|---|---|---|
| 20 | Pending | 9:00 |
| 20 | In Progress | 11:30 |

**Why two tables and not one?** With one, each status change would erase the last, and we would not know what the report went through or when.

**A nice detail:** when a report is sent, the report and its first history row are saved **together as one operation**. Either both are saved or neither is. This is called a transaction.

**Note:** times on the site are in universal time (UTC), so in winter they are **two hours behind Egypt**. If anyone asks, that is why.

## 6.10) The scripts (automation)

A script is a file of steps that run by themselves instead of by hand. We have 8:

| What does it do? | When do we need it? |
|---|---|
| Builds everything in AWS from scratch | Once, at the beginning |
| Copies the project to the server and starts it | After any change |
| Prepares the server (disk, Docker, passwords) | Runs automatically with the one above |
| Starts the server and finds the new address | Every time we open the lab |
| Saves a copy to our own computer | Before we close the lab |
| Saves a copy of the database to S3 | Whenever we like |
| Restores a copy and confirms it is good | To prove the backup works |
| Runs the 35 tests | After any big change |

**Advantage of commands over the AWS website:** they repeat exactly the same way every time, and no step is forgotten.
**Disadvantage:** there is no picture to look at, and if one stops halfway you must clean up by hand.

**The scripts are built to stop when something goes wrong** rather than continue and cause damage, and none of them contains a password or a key.

## 6.11) Git and documentation

- **Git:** the project is saved in a repository on our own computer. Before saving, we checked that none of the server's passwords were in it.
- **README:** a stranger can open it and run the project.
- **The report:** everything in detail, with pictures and evidence.
- **The presentation:** 18 slides.

---

# 7) How did we test it?

The instructor asks for 8 tests, and all of them passed:

| Test | What did we do? | Result |
|---|---|---|
| **T1** Reachability | Sent a report with a photo from a browser | Saved, and returned a number |
| **T2** Container cooperation | Confirmed that the site talks to the database | Both healthy |
| **T3** Persistence | Deleted and recreated the containers; stopped and started the server | All reports still there |
| **T4** Storage protection | Damaged a photo and restored its old version; tried to open one without permission | Restored exactly; opening was refused |
| **T5** Recovery | Made a new disk from the copy | Same data |
| **T6** Security | Tried the closed doors | Refused |
| **T7** Automation | Ran the scripts | They worked |
| **T8** Failure | Broke something and fixed it | It came back |

## The 35 tests

One script runs 35 checks on the real site, then reports how many passed and failed. They fall into six groups.

### Group 1: normal use (8 tests)

| Test | Result |
|---|---|
| The home page opens | ✅ |
| The site can see the database | ✅ |
| A report without a photo returns a number | ✅ |
| A report with a photo returns a number | ✅ |
| The right password opens the staff dashboard | ✅ |
| The reporter sees the new status | ✅ |
| The history shows both statuses | ✅ |
| The filter shows matches and hides the rest | ✅ |

### Group 2: wrong input (6 tests)

| Test | Result |
|---|---|
| An empty title | Rejected ✅ |
| A category that does not exist | Rejected ✅ |
| A normal file named like a photo | Rejected ✅ |
| A 5.5 MB photo | Rejected ✅ |
| A 9 MB photo | Rejected ✅ |
| Nothing rejected was saved | ✅ |

### Group 3: attacks and access (6 tests)

| Test | Result |
|---|---|
| XSS: code in a report title | Shown as plain text ✅ |
| SQL injection in the report number | Found nothing ✅ |
| Opening the dashboard without signing in | Asked for a password ✅ |
| A wrong password | Rejected ✅ |
| Changing a status without signing in | Ignored ✅ |
| Opening a photo without signing in | Refused ✅ |

**Note:** because of the XSS test, the staff dashboard contains reports with a strange title that includes the word "script". **This is intentional** and proves the protection works. If someone asks, it is a point in our favor.

### Group 4: photos and S3 (7 tests)

| Test | Result |
|---|---|
| The temporary link opens the photo | ✅ |
| The link lasts exactly 300 seconds | ✅ |
| The same photo without a signature | Refused ✅ |
| Keeping old versions is on | ✅ |
| Encryption is on | ✅ |
| Public access is blocked (4 of 4 settings) | ✅ |
| An unencrypted connection | Refused ✅ |

### Group 5: the network (4 tests)

| Test | Result |
|---|---|
| The database door is closed from outside | ✅ |
| Only two doors are open | ✅ |
| The control door is not open to everyone | ✅ |
| The closed part has no road to the internet | ✅ |

### Group 6: data and keys (4 tests)

| Test | Result |
|---|---|
| The database really is on the separate disk | ✅ |
| There are no AWS keys inside the container | ✅ |
| The site is healthy after the containers are recreated | ✅ |
| All reports are still there | ✅ |

**Total: 8 + 6 + 6 + 7 + 4 + 4 = 35**

**Warning:** do not run this script during the presentation. It adds test reports and takes the site down for a few seconds.

---

# 8) We broke it, then fixed it

## The failure experiments

**Experiment 1: we crashed the site.**
We killed the website program suddenly. Docker noticed and started it again **by itself**. It was back in **1.6 seconds**.

**Experiment 2: we stopped the database.**
The site hung. We checked the containers, saw that the database was stopped, and started it **by hand**. It was back **1.4 seconds** after the command.

**Why did the first come back by itself but not the second?** A good question to expect. Our rule says: restart it if it **crashed**, but if **we stopped it ourselves**, we meant to, so leave it.

## If something goes wrong, how do we think?

The instructor may break something in front of you and say, "Fix it." Follow this order:

1. **Does the site open?** If not, continue.
2. **Is the address right?** It may have changed.
3. **Is the address right?** After the bonus the site is only at `https://somrs-aiu.duckdns.org`; `http://IP` no longer opens.
4. **Is the server running?** Check on the AWS website.
5. **Are the containers running?** See which one is stopped and which is healthy.
6. **Read the logs** of the one that stopped.
7. **Start it** and confirm it is healthy again.

Talk while you do it. **How you think matters** as much as the fix.

## Backups

We have three methods, **and we restored from all three**:

| Method | What does it protect against? | How did we test it? |
|---|---|---|
| **Disk copy** (snapshot) | The whole disk failing | Made a new disk from it, ran a temporary database on it, and found the same data |
| **Database copy** in S3 | Someone deleting data by mistake | Restored it into a new database and found it correct |
| **Old S3 versions** | A photo being deleted or changed | Damaged a file and restored it exactly as it was |

**A strong sentence to say:** "A backup that has never been restored is not a backup. We restored ours."

---

# 9) Our decisions: why this and not that?

The instructor asks for three decisions where we compared options.

## Decision 1: where do we store photos?

| Option | Advantages | Disadvantages |
|---|---|---|
| **S3** ✅ | Temporary links; old versions can be recovered | Slightly more code |
| The server's disk | Easier | No temporary links and no old versions |
| Inside the database | Everything in one place | The database grows and slows down |

**We chose S3.**

## Decision 2: a database container or a ready service?

AWS has a service called RDS that manages the database for you.

| Option | Advantages | Disadvantages |
|---|---|---|
| **Container** ✅ | No extra cost, and the project requires containers | We are responsible for backups and updates |
| RDS | Does all of that by itself | An extra charge every hour |

**We chose the container.** For a real project with many users, we would choose RDS.

## Decision 3: build the site image in one stage or two?

| Option | Size | Extra tools left in the final version? |
|---|---|---|
| One stage | 659 MB | Yes |
| **Two stages** ✅ | **574 MB** | No |

**We chose two stages** because the result is smaller and safer. These numbers were **measured**, not estimated.

---

# 10) Cost

If everything ran all month, 24 hours a day:

| Item | Estimated monthly cost |
|---|---|
| The server | $15.18 |
| The public address (IP) | $3.65 |
| Disks and snapshots | $1.69 |
| S3 | $0.10 |
| **Total** | **$20.62** |

**Important:** these are **estimates** from the proposal. They must be checked in the AWS Pricing Calculator before submission.

**How do we save?** We stop the server when we do not need it, we chose a small size, and we use no NAT Gateway and no fixed address.

**Hidden costs:** disks and snapshots are charged **even when the server is stopped**, and old versions in S3 keep taking space.

---

# 11) Weaknesses of the project

Say these before the instructor finds them. It shows that you understand:

| Weakness | What does it mean? | With more time, what would we do? |
|---|---|---|
| No HTTPS (**fixed after the bonus**) | Traffic between the browser and the site was not encrypted, including the password | Done: Caddy with a Let's Encrypt certificate on a DuckDNS domain |
| One server | If it fails, the whole site fails | Two servers with a load balancer |
| The address changes | We must tell people the new address | A fixed address or a domain name |
| Report numbers are sequential | Anyone can try numbers and read other people's reports (but not the photos) | Random numbers |
| One password for all staff | We cannot tell who changed what | An account for each person |
| No limit on sign-in attempts | Someone could keep guessing passwords | Lock after 5 attempts |
| Backups are manual | If we forget, there is no new copy | Automatic scheduling |
| Pages hang when the database is down | The user does not know what is wrong | An error message after a few seconds |

---

# 12) Who explains what?

The presentation has 18 slides and takes 12 to 15 minutes, so each person has about **two minutes**.

## Youssef Barakat: problem, architecture and decisions

**Slides:** cover, problem, architecture, live demo, decisions.

**What to say:**

> "Maintenance problems are usually reported in chats, so they get lost. SOMRS gives every problem one record with a number and a status. Users enter through the Internet Gateway and reach one EC2 server. The website container saves the report in the database and uploads the photo to S3."

**Must know well:** sections 1, 4 and 9.

## Ahmed Elhagary: server and network

**Slides:** route tables and inbound rules, addresses, the server on AWS, the rules on AWS.

**What to say:**

> "We built our own VPC with a public and a private subnet. The server is in the public subnet, because only that subnet has a route to the Internet Gateway. Only two ports are open: port 80 for everyone, and port 22 for one team address. The database is protected twice: there is no rule for port 3306, and Docker does not publish it."

**Must know well:** 6.1, 6.2, 6.3 and the compound example.

## Mohamed Alaa: permissions and storage

**Slides:** no keys on the server, storage, the EBS disk, the S3 photos.

**What to say:**

> "No AWS keys are stored on the server. It uses LabRole, which gives temporary credentials. The database is on a separate EBS volume, so the data stays even if the container is deleted. Photos are in a private S3 bucket, and staff open them with a link that expires after five minutes."

**Must know well:** 6.4, 6.5, 6.6, and the backups in section 8.

## Ahmed Dwedar: Docker

**Slides:** the two containers, the containers running on the server, and storage together with Mohamed Alaa.

**What to say:**

> "We split the project into two containers: one for the website and one for the database. They talk over a private Docker network. Each has a health check and restarts by itself if it crashes. A multi-stage build made our image 13 percent smaller."

**Must know well:** all of 6.7, with its numbers.

## Mahmoud Hossam: automation and cost

**Slides:** we broke it then recovered it, cost.

**What to say:**

> "We have eight scripts that build, deploy, back up and test the system. We crashed the website and it came back by itself in 1.6 seconds. We stopped the database and it came back 1.4 seconds after we restarted it. The estimated cost is about 20 dollars a month."

**Must know well:** 6.10, section 8 and section 10.

## Mohamed Ahmed: testing and documentation

**Slides:** tests.

**What to say:**

> "We wrote a script with 35 automated tests, and all of them passed. They cover normal use, wrong input, attacks, the network and storage. For example, we tried SQL injection and script injection, and both failed."

**Must know well:** section 7 and section 11.

## Slide by slide

| # | Slide | Who? | The main point |
|---|---|---|---|
| 1 | SOMRS | Youssef | Introduce the team and the project |
| 2 | The problem | Youssef | Reports get lost in chats |
| 3 | Architecture | Youssef | One server, two containers, protected data |
| 4 | Live demo | Youssef | Send a report and change its status live |
| 5 | Routes and rules | Elhagary | Only two doors are open |
| 6 | Addresses | Elhagary | Three layers of addresses |
| 7 | The server on AWS | Elhagary | Running, and here is the proof |
| 8 | The rules on AWS | Elhagary | No rule for the database |
| 9 | No keys | Alaa | Temporary permissions from LabRole |
| 10 | The containers | Dwedar | Each has its own job |
| 11 | Running on the server | Dwedar | Both are healthy |
| 12 | Storage | Dwedar and Alaa | Data outlives the container |
| 13 | The EBS disk | Alaa | We copied it and restored it |
| 14 | The S3 photos | Alaa | Private, with a temporary link |
| 15 | Decisions | Youssef | Three decisions with evidence |
| 16 | Tests | Mohamed Ahmed | 35 of 35 |
| 17 | Broke it and recovered it | Mahmoud | 1.6 and 1.4 seconds |
| 18 | Cost and limits | Mahmoud | About 20 dollars, and our weaknesses |

## The live demo, step by step

**Fifteen minutes before:** open the lab, start the server, open the site with the new address, and update the address on slide 6.

**In front of the instructor:**

1. Open the report page. Say: "I am a student who has just found a problem."
2. Fill in the form, add a photo and send it.
3. Show the **report number**.
4. Open the staff page and sign in.
5. Show the report with its photo. Say: "This photo comes from S3 through a link that lasts five minutes."
6. Change the status to In Progress.
7. Go back to the tracking page and enter the number. Show that the status changed and the history was recorded.

**If the site does not open:** stay calm. Slide 4 has screenshots of the site, so explain from those.

## Presentation tips

- **Do not read from the slide.** Speak as if you are telling a friend.
- **Whenever you say what, say why.** Not just "we used S3", but "we used S3 **so that** the photos stay private".
- **Mention a number.** Numbers convince people: 35 of 35, 1.6 seconds, 13%.
- **If you do not know, say so.** It is better than a wrong answer.
- **Separate what we measured from what we estimated.** Times and sizes are **measured**. The cost is **estimated**.

## If you are asked about a part that is not yours

Do not say, "That is not my part." Say what you know from this file, then add that your teammate can continue.

## If you are asked whether you used AI

**Tell the truth.** Yes, we used Claude. It wrote most of the code and scripts and helped with the AWS setup and the report. This is **written in the report**, in Appendix B, and the instructor asks for it to be declared. What matters is that you **understand** everything and can explain it.

---

# 13) Discussion questions and answers

## General

**Explain your project in one sentence.**
A maintenance reporting system that runs in two containers on one AWS server, with the database on a separate disk and the photos in S3.

**Why did you choose this idea?**
It is a real problem, it has two different kinds of use (reporter and staff), it has data that must be kept, and its photos give a real reason to use S3.

**Why not just run the site on your own computer?**
If our computer is off, the site is down, and people outside cannot reach it. In the cloud it works for anyone, anywhere.

**Who is responsible for security, you or AWS?**
Both. AWS is responsible for the buildings and hardware. We are responsible for the operating system, the containers, the network rules and the data. This is called shared responsibility.

**What if 10,000 people visited at once?**
This server probably could not handle it, and we have not tested that. The solution is a bigger server, or several servers behind a load balancer, with the database moved to its own service.

**What was the hardest problem?**
The container could not get its permissions from AWS until we raised the allowed number of steps.

**If you did it again, what would you change?**
Add HTTPS from the start, make backups automatic, and give each staff member an account.

**Why did you use PHP and MySQL when the proposal said Flask and PostgreSQL?**
The site is simple pages and forms, and PHP suits that without a framework. The change is explained in the report.

## Server and network

**What if you removed the open part's route to the gate?**
The site would disappear from the internet, because the server could not reach the gate.

**Why is the server in the open part? Is that not dangerous?**
People must be able to reach it. The guard allows visitors through the website door only. The server also needs the internet to download software.

**Why is the database not in the closed part?**
That needs a second server, which adds cost and complexity. The requirements say the core design is one server and the second is optional.

**How do you know the database is not open?**
We tried to connect to it from outside and could not. It is in our test table.

**Why does the address keep changing?**
A normal public address is temporary. A fixed one may cost money and needs the instructor's approval.

**What is the difference between a Security Group and a NACL?**
The Security Group protects the server and remembers connections, so replies go out automatically. The NACL protects the whole area and does not remember.

## Storage

**What if the disk fails?**
We make a new disk from the latest snapshot. We lose only what was written after it.

**What if someone deletes a photo by mistake?**
The old version is still in S3, and we restore it.

**What if someone learns a photo's name?**
They cannot open it without a signed link.

**Are snapshots automatic?**
No, we make them by hand. That is one of our weaknesses.

**What is the difference between EBS and S3?**
EBS is a disk attached to one server and suits a database. S3 stores files that anything with permission can reach and suits photos and backups.

## Docker

**What is the difference between Docker and a virtual machine?**
A virtual machine is a full computer with its own operating system, so it is heavy. A container shares the server's system, so it is light and starts in seconds.

**What is the difference between an image and a container?**
The image is the template. The container is a running copy of it.

**If you delete the container, is the data lost?**
No, because the data is on the separate disk. We tested it.

**Why did you not use a ready-made image for the site?**
The requirements ask the team to write its own Dockerfile, and our site needs specific libraries.

**How do the containers find each other?**
Over an internal network that Docker created. The site knows the database's address.

**Does the site run as the administrator (root)?**
The main program does, so it can open door 80. The processes that actually serve visitors run as a normal user.

**Why did the database not restart by itself when you stopped it?**
Because we stopped it on purpose. The rule restarts only what crashes.

## Security

**Where is the password stored?**
In a secret file on the server, not in the code and not in Git.

**What if someone stole all the code?**
They would find no server passwords and no keys.

**Is the site 100% secure?**
No, and nothing is. At submission our biggest gap was the lack of HTTPS. The bonus closed it: the site now uses HTTPS with a real certificate and port 80 is closed. What remains: one server and one shared staff password.

**How did you add HTTPS?**
At submission we had none, because it needs a fixed domain name and our address changes every session. For the bonus we added a free DuckDNS domain that `lab_start.sh` updates each session, and Caddy obtains and renews a Let's Encrypt certificate.

**How did you stop SQL injection?**
What users type is always sent to the database as data, never as commands. We tried the attack and it failed.

**How did you stop XSS?**
Everything users type is shown as plain text. The strange report title in the dashboard is proof.

## Operations

**What if the server were deleted right now?**
We have a script that builds everything, a script that deploys the project, and a copy of the data. To be honest, **a full rebuild from zero with the new deployment script has not been tested**, but restoring the data has.

**Why are commands better than the mouse?**
They repeat exactly, they can be saved, and anyone on the team can run them.

**How would you know the site is down?**
The health check shows it, but nothing alerts us. We could add a CloudWatch alarm.

**What will you do when the project is over?**
Delete everything from AWS so it does not use up credit. The steps are written down.

---

# 14) Summary

If you remember only ten things, remember these:

1. **SOMRS** is a maintenance reporting system. Every problem gets a number and a status.
2. It runs on **one server in AWS**, inside our own private network.
3. It has **two containers**: one for the site and one for the database.
4. **The database** is on a separate disk and is closed to the internet in two ways.
5. **The photos** are in S3, private, and open through a 5-minute link.
6. **There are no secret keys** on the server. It gets its permissions from LabRole.
7. **Only two doors are open:** the site for everyone, and control for one computer.
8. **35 of 35 tests** passed.
9. **Three backup methods**, and we restored from all of them.
10. **Our two biggest weaknesses at submission:** no HTTPS (fixed by the bonus), and only one server (still true).

Good luck, team.
