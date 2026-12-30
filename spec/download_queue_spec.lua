package.path = "./?.lua;./readeck.koplugin/?.lua;" .. package.path

local install_koreader_stubs = require("spec.support.koreader_stubs")

-- Links added while offline used to be lost when the server failed or timed
-- out during the next sync: the queue was emptied whatever the answer was.
describe("offline link queue", function()
    local Errors, Readeck, disk, shown, sent, answers, fetched

    local function copy(value)
        if type(value) ~= "table" then
            return value
        end
        local result = {}
        for key, item in pairs(value) do
            result[key] = copy(item)
        end
        return result
    end

    -- One copy of the plugin, as KOReader makes for the file browser and for
    -- the reader. They share the settings file (`disk`).
    local function new_instance()
        local instance = setmetatable({ auto_tags = "" }, { __index = Readeck })
        instance.rd_settings = instance:readSettings()
        instance.download_queue = instance.rd_settings.data.readeck.download_queue or {}
        instance._api = {
            create_bookmark = function(_, body)
                table.insert(sent, body.url)
                local answer = answers[body.url]
                if type(answer) == "function" then
                    answer = answer()
                end
                if answer then
                    return nil, answer
                end
                return { id = "new" }
            end,
        }
        instance.getBearerToken = function()
            return true
        end
        instance.showSyncStatus = function() end
        instance.closeSyncStatus = function() end
        instance.fetchArticlesThenContinue = function()
            fetched = fetched + 1
        end
        instance.sync_in_progress = true
        return instance
    end

    before_each(function()
        install_koreader_stubs()
        disk = {}
        shown = {}
        sent = {}
        answers = {}
        fetched = 0
        package.loaded["frontend/luasettings"] = {
            open = function()
                local data = copy(disk)
                return {
                    data = data,
                    readSetting = function(_, key, default)
                        if data[key] == nil then
                            data[key] = default
                        end
                        return data[key]
                    end,
                    saveSetting = function(_, key, value)
                        data[key] = value
                    end,
                    flush = function()
                        disk = copy(data)
                    end,
                }
            end,
        }
        package.loaded["ui/uimanager"] = {
            show = function(_, widget)
                table.insert(shown, widget.text)
            end,
            close = function() end,
            forceRePaint = function() end,
            scheduleIn = function(_, _, callback)
                callback()
            end,
            unschedule = function() end,
        }
        Errors = require("readeck.net.errors")
        Readeck = dofile("readeck.koplugin/main.lua")
    end)

    local function queue(...)
        disk = { readeck = { download_queue = { ... } } }
    end

    it("empties the queue when Readeck takes every link, without a message", function()
        queue("https://a.example/", "https://b.example/")
        local instance = new_instance()
        instance:processDownloadQueueThenContinue()

        assert.are.same({ "https://a.example/", "https://b.example/" }, sent)
        assert.are.same({}, instance.download_queue)
        assert.are.same({}, disk.readeck.download_queue)
        assert.are.same({}, shown)
        assert.are.equal(1, fetched)
    end)

    it("keeps every link and stops at the first one when the server cannot be reached", function()
        queue("https://a.example/", "https://b.example/", "https://c.example/")
        answers["https://a.example/"] = Errors.new(Errors.KIND.NETWORK_ERROR)
        local instance = new_instance()
        instance:processDownloadQueueThenContinue()

        assert.are.same({ "https://a.example/" }, sent)
        assert.are.same({ "https://a.example/", "https://b.example/", "https://c.example/" }, instance.download_queue)
        assert.are.same(instance.download_queue, disk.readeck.download_queue)
        assert.are.same({ "Links not sent, kept for the next sync: 3" }, shown)
        assert.are.equal(1, fetched)

        answers = {}
        instance:processDownloadQueueThenContinue()
        assert.are.same({}, disk.readeck.download_queue)
    end)

    it("stops when the proxy in front of Readeck cannot reach it", function()
        queue("https://a.example/", "https://b.example/")
        answers["https://a.example/"] = Errors.new(Errors.KIND.HTTP_ERROR, 502)
        local instance = new_instance()
        instance:processDownloadQueueThenContinue()

        assert.are.same({ "https://a.example/" }, sent)
        assert.are.equal(2, #disk.readeck.download_queue)
    end)

    it("does not send a link again when the connection drops after it", function()
        queue("https://a.example/", "https://b.example/", "https://c.example/")
        answers["https://b.example/"] = Errors.new(Errors.KIND.NETWORK_ERROR)
        new_instance():processDownloadQueueThenContinue()

        assert.are.same({ "https://b.example/", "https://c.example/" }, disk.readeck.download_queue)
    end)

    it("keeps a link that got a server error and still sends the others", function()
        queue("https://a.example/", "https://b.example/", "https://c.example/")
        answers["https://b.example/"] = Errors.new(Errors.KIND.HTTP_ERROR, 500, "500", "database is locked")
        new_instance():processDownloadQueueThenContinue()

        assert.are.equal(3, #sent)
        assert.are.same({ "https://b.example/" }, disk.readeck.download_queue)
        assert.are.same({ "Links not sent, kept for the next sync: 1" }, shown)
    end)

    it("removes a link that Readeck refuses, and names it with the reason", function()
        queue("nonsense", "https://b.example/")
        answers["nonsense"] = Errors.new(Errors.KIND.HTTP_ERROR, 422, "422", "url: invalid URL")
        new_instance():processDownloadQueueThenContinue()

        assert.are.equal(2, #sent)
        assert.are.same({}, disk.readeck.download_queue)
        assert.are.same({
            "Readeck refused these links, so they left the queue:\nnonsense (url: invalid URL)",
        }, shown)
    end)

    it("keeps the links and ends the sync while it waits for a login", function()
        queue("https://a.example/", "https://b.example/")
        answers["https://a.example/"] = Errors.new(Errors.KIND.AUTH_PENDING, 401)
        local instance = new_instance()
        instance:processDownloadQueueThenContinue()

        assert.are.same({ "https://a.example/" }, sent)
        assert.are.equal(2, #disk.readeck.download_queue)
        assert.are.same({}, shown)
        assert.are.equal(0, fetched)
        assert.is_false(instance.sync_in_progress)
    end)

    it("keeps a link added while the queue is being sent", function()
        queue("https://a.example/", "https://b.example/")
        local instance = new_instance()
        answers["https://b.example/"] = function()
            instance:addToDownloadQueue("https://new.example/")
        end
        instance:processDownloadQueueThenContinue()

        assert.are.same({ "https://new.example/" }, instance.download_queue)
        assert.are.same({ "https://new.example/" }, disk.readeck.download_queue)
    end)

    it("sees links that the other copy of the plugin added or sent", function()
        queue("https://a.example/")
        local file_browser = new_instance()
        local reader = new_instance()
        reader:addToDownloadQueue("https://b.example/")

        file_browser:processDownloadQueueThenContinue()
        assert.are.same({ "https://a.example/", "https://b.example/" }, sent)

        reader:addToDownloadQueue("https://c.example/")
        assert.are.same({ "https://c.example/" }, disk.readeck.download_queue)
    end)
end)
